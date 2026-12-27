// Runs Lighthouse against every page in _site and fails if any category scores
// below 100. Build the site first: scripts/check.sh leaves one behind.
//
//   bash scripts/lighthouse.sh                    every page
//   bash scripts/lighthouse.sh /contact /tags/x   only these pages
//
// Pages checked at the same time slow each other down, which lowers Performance.
// So a page below 100 is measured again on its own once the others are done, up to
// ATTEMPTS times in all, and each category keeps its best score.
import { fork } from "node:child_process";
import { createServer } from "node:http";
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  rmSync,
  statSync,
  writeFileSync,
} from "node:fs";
import { availableParallelism } from "node:os";
import { extname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { gzipSync } from "node:zlib";

const SITE = resolve(fileURLToPath(import.meta.url), "../../../_site");
const REPORTS = process.env.LIGHTHOUSE_REPORTS;
const CATEGORIES = ["performance", "accessibility", "best-practices", "seo"];
const MINIMUM = 100;
const ATTEMPTS = Number(process.env.LIGHTHOUSE_ATTEMPTS || 3);
// More than one per core makes pages look slower than they are
const WORKERS = Number(
  process.env.LIGHTHOUSE_WORKERS || availableParallelism()
);

// These screenshots are too small to look sharp on a phone, and no larger copy
// exists. Replace the image, then remove its page from this list. Everything
// else on these pages still has to pass.
const LOW_RESOLUTION_IMAGES = [
  "/blog/auto-update-copyright-drupal-footer",
  "/blog/configure-cloudflare-dns-to-work-with-netlify",
  "/blog/configure-drupals-search-api-search-field-collections-and-paragraphs",
  "/blog/customize-video-thumbnail-drupal",
  "/blog/drupal-configure-smtp-module-work-gmail-updated",
  "/blog/track-link-clicks-drupal",
];

const TYPES = {
  ".css": "text/css",
  ".html": "text/html; charset=utf-8",
  ".ico": "image/x-icon",
  ".jpeg": "image/jpeg",
  ".jpg": "image/jpeg",
  ".js": "text/javascript",
  ".gif": "image/gif",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".txt": "text/plain",
  ".webmanifest": "application/manifest+json",
  ".webp": "image/webp",
  ".woff2": "font/woff2",
  ".xml": "text/xml",
};
const COMPRESSED = [".css", ".html", ".js", ".svg", ".webmanifest", ".xml"];

if (process.send) {
  await work();
} else {
  await main();
}

// A child process: one Chrome, one page at a time
async function work() {
  const { default: lighthouse } = await import("lighthouse");
  const { launch } = await import("chrome-launcher");
  const chrome = await launch({
    chromePath: process.env.SE_BROWSER_PATH || process.env.CHROME_PATH,
    chromeFlags: [
      "--headless=new",
      // Chrome won't start as root with its sandbox on
      ...(process.getuid?.() === 0 ? ["--no-sandbox"] : []),
    ],
  });

  process.on("message", async (url) => {
    if (!url) {
      await chrome.kill();
      process.exit(0);
    }
    try {
      const { lhr } = await lighthouse(url, {
        port: chrome.port,
        onlyCategories: CATEGORIES,
        disableFullPageScreenshot: true, // Not scored, and slow on long pages
        logLevel: "silent",
      });
      process.send({ lhr });
    } catch (error) {
      process.send({ error: String(error?.stack || error) });
    }
  });
  process.send({ ready: true });
}

async function main() {
  if (!existsSync(join(SITE, "index.html"))) {
    fail("There is no built site in _site. Run bash scripts/check.sh first.");
  }

  const { pages, redirects } = findPages();
  const chosen = process.argv.slice(2);
  const unknown = chosen.filter((page) => !pages.includes(page));
  if (unknown.length) fail(`Not pages of this site: ${unknown.join(", ")}`);

  const queue = (chosen.length ? chosen : pages).map((page) => ({
    page,
    attempt: 1,
    best: {},
  }));
  const total = queue.length;
  if (!total) fail("Found no pages to check.");
  if (REPORTS) {
    rmSync(REPORTS, { recursive: true, force: true });
    mkdirSync(REPORTS, { recursive: true });
  }

  const server = await serve();
  const origin = `http://localhost:${server.address().port}`;
  console.log(
    `Checking ${total} pages with ${WORKERS} workers, ` +
      `skipping ${redirects.length} that redirect to another site`
  );

  const done = [];
  const retries = [];
  await Promise.all(
    Array.from({ length: Math.min(WORKERS, total) }, () =>
      runWorker(queue, done, retries, origin)
    )
  );
  if (retries.length) await runWorker(retries, done, retries, origin);
  server.close();

  if (done.length !== total) fail(`Only ${done.length} of ${total} finished.`);

  const failed = done
    .filter((item) => !passes(item))
    .sort((a, b) => a.page.localeCompare(b.page));
  const allowed = done.filter(({ allowed }) => allowed).length;
  const retried = done.filter(({ attempt }) => attempt > 1).length;
  for (const { page, best, problems } of failed) {
    console.log(`\n${page}  ${format(best)}`);
    for (const problem of problems) console.log(`  - ${problem}`);
  }
  console.log(
    `\n${
      total - failed.length - allowed
    } of ${total} pages score ${MINIMUM}, ` +
      `${allowed} are allowed a low-resolution image, ` +
      `${failed.length} failed (${retried} needed more than one run)`
  );
  process.exitCode = failed.length ? 1 : 0;
}

function runWorker(queue, done, retries, origin) {
  return new Promise((finish, abort) => {
    const child = fork(fileURLToPath(import.meta.url));
    let item;

    const next = () => {
      item = queue.shift();
      child.send(item ? origin + item.page : null);
    };
    child.on("message", ({ ready, lhr, error }) => {
      if (!ready) {
        record(item, lhr, error);
        const again = !passes(item) && item.attempt < ATTEMPTS;
        if (again) retries.push({ ...item, attempt: item.attempt + 1 });
        else done.push(item);
      }
      next();
    });
    child.on("error", abort);
    child.on("exit", (code) =>
      code ? abort(new Error(`A worker stopped with code ${code}`)) : finish()
    );
  });
}

function record(item, lhr, error) {
  if (error || lhr.runtimeError) {
    item.problems = [error || lhr.runtimeError.message];
    return;
  }
  item.allowed =
    LOW_RESOLUTION_IMAGES.includes(item.page) &&
    failedAudits(lhr, "best-practices").join() === "image-size-responsive";
  for (const id of CATEGORIES) {
    const score = Math.round((lhr.categories[id].score ?? 0) * 100);
    item.best[id] = Math.max(item.best[id] ?? 0, score);
  }
  item.problems = CATEGORIES.filter((id) => item.best[id] < MINIMUM).flatMap(
    (id) =>
      failedAudits(lhr, id).map((audit) => {
        const { title, displayValue } = lhr.audits[audit];
        return `${id}: ${title}${displayValue ? ` (${displayValue})` : ""}`;
      })
  );
  if (REPORTS) {
    const name = item.page.replaceAll("/", "_");
    writeFileSync(
      join(REPORTS, `${name}.${item.attempt}.json`),
      JSON.stringify(lhr)
    );
  }
}

function failedAudits(lhr, category) {
  return lhr.categories[category].auditRefs
    .filter(({ id, weight }) => {
      const { score } = lhr.audits[id];
      return weight > 0 && score !== null && score < 1;
    })
    .map(({ id }) => id);
}

function passes({ best, allowed }) {
  return CATEGORIES.every(
    (id) => best[id] >= MINIMUM || (id === "best-practices" && allowed)
  );
}

function format(scores) {
  return CATEGORIES.map((id) => `${id} ${scores[id] ?? "none"}`).join(", ");
}

// Every page a visitor can read, at the URL that Netlify serves it from
function findPages() {
  const pages = [];
  const redirects = [];
  for (const file of readdirSync(SITE, { recursive: true }).sort()) {
    if (!file.endsWith(".html")) continue;
    // Only built for the tests and the social images
    if (/^(fixtures|open-graph)\//.test(file)) continue;

    const page = "/" + file.replace(/(^|\/)index\.html$|\.html$/, "$1");
    const html = readFileSync(join(SITE, file), "utf8");
    if (html.includes('<meta http-equiv="refresh"')) redirects.push(page);
    else pages.push(page);
  }
  return { pages, redirects };
}

// Netlify compresses text and serves /page from page.html, so do the same here
function serve() {
  const server = createServer((request, response) => {
    const path = decodeURIComponent(new URL(request.url, "http://x").pathname);
    const file = [path, `${path}.html`, join(path, "index.html")]
      .map((candidate) => join(SITE, candidate))
      .find(
        (candidate) => existsSync(candidate) && statSync(candidate).isFile()
      );
    if (!file) {
      response.writeHead(404).end();
      return;
    }

    const type = extname(file);
    let body = readFileSync(file);
    const headers = {
      "content-type": TYPES[type] || "application/octet-stream",
      "cache-control": "public,max-age=0,must-revalidate",
    };
    if (COMPRESSED.includes(type)) {
      body = gzipSync(body);
      headers["content-encoding"] = "gzip";
    }
    response.writeHead(200, headers).end(body);
  });
  return new Promise((ready) =>
    server.listen(0, "localhost", () => ready(server))
  );
}

function fail(message) {
  console.error(`lighthouse: ${message}`);
  process.exit(1);
}
