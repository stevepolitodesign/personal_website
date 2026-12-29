// Draws the dithered backgrounds: banner, featured post, Vim screen, footer and code blocks.
// Everything is still. It draws once the font is ready, and again when a box changes size.
//
//   data-pixels="red"    banner        light from the top left, shadow to the bottom right
//   data-pixels="pale"   featured post same directions, light grays
//   data-pixels="about"  Vim screen    same directions, dark grays, dimmer
//   data-pixels="dark"   footer        light from the top right, shadow to the bottom left
//
// Each box needs an empty <canvas aria-hidden="true"> and a [data-ink] element: the text that casts the shadow.
const COLORS = {
  red: ["#4a0a14", "#961c2a", "#dc3545", "#f4969f", "#ffffff"],
  dark: ["#121416", "#212529", "#343a40", "#6c757d", "#ffffff"],
  pale: ["#adb5bd", "#d5dadf", "#f1f3f5", "#ffffff", "#343a40"], // the last one is the text
};
COLORS.about = COLORS.dark;
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

// Picks one of the four background colors for a pixel, by comparing it with a repeating 8 by 8 grid of
// thresholds (a Bayer matrix). This gives the even pattern of old game screens.
function step(tone, x, y) {
  let t = 0;
  for (let b = 0; b < 3; b++)
    t = t * 4 + [0, 2, 3, 1][(((y >> b) & 1) << 1) | ((x >> b) & 1)];
  return Math.max(0, Math.min(3, Math.floor(tone * 4 + (t + 0.5) / 64)));
}

// The background of a code block. The brightest gray never sits behind the code.
function drawCode(pre) {
  const w = Math.ceil(pre.offsetWidth / 2);
  const h = Math.ceil(pre.offsetHeight / 2);
  if (w < 50 || pre.dataset.drawn === `${w}x${h}`) return;
  pre.dataset.drawn = `${w}x${h}`;
  const canvas = document.createElement("canvas");
  const context = canvas.getContext("2d");
  canvas.width = w;
  canvas.height = h;
  const image = context.createImageData(w, h);
  const out = new Uint32Array(image.data.buffer);
  const grays = COLORS.dark
    .slice(0, 4)
    .map(rgb)
    .map(([r, g, b]) => ((255 << 24) | (b << 16) | (g << 8) | r) >>> 0);
  for (let y = 0, n = 0; y < h; y++)
    for (let x = 0; x < w; x++, n++)
      out[n] = grays[step(0.5 - 0.16 * (1 - x / w) - (0.22 * y) / h, x, y)];
  context.putImageData(image, 0, 0);
  pre.style.background = `#212529 url(${canvas.toDataURL()}) 0 0/${w * 2}px ${h * 2}px no-repeat`;
}

// Picks the biggest crisp title size (a multiple of 11) that keeps words whole and leaves the shadow some room.
function fitTitle(banner, title) {
  const room = innerHeight * 0.52;
  for (const size of [88, 66, 44, 33, 22]) {
    title.style.fontSize = `${size}px`;
    const roomy =
      title.offsetHeight <= room &&
      (!placeNews(banner, title) || banner.offsetHeight <= innerHeight + 1);
    if (title.scrollWidth <= title.clientWidth && (roomy || size === 33))
      return;
  }
}

// Home only: narrows the list of posts until its bottom left corner is inside the title's shadow.
function placeNews(banner, title) {
  const news = banner.querySelector("[data-news]");
  if (!news) return false;
  const range = document.createRange();
  range.selectNodeContents(title);
  news.style.removeProperty("--news");
  // A narrower list is taller, which moves the shadow a little, so go again
  for (let i = 0; i < 4; i++) {
    const o = banner.getBoundingClientRect();
    const n = news.getBoundingClientRect();
    const q = range.getBoundingClientRect();
    const slope =
      (o.right - (q.left + q.right) / 2) / (o.bottom - (q.top + q.bottom) / 2);
    const edge =
      q.left +
      (n.bottom - q.bottom + 0.3 * parseFloat(title.style.fontSize)) * slope;
    news.style.setProperty(
      "--news",
      `${Math.max(240, Math.min(600, n.right - edge - 20))}px`
    );
  }
  return true;
}

function drawBox(box) {
  if (box.offsetWidth < 100) return; // hidden or mid-resize
  const kind = box.dataset.pixels;
  const colors = COLORS[kind].map(rgb);
  const mirrored = kind === "dark";
  const canvas = box.querySelector("canvas");
  const ink = box.querySelector("[data-ink]");
  if (kind === "red") fitTitle(box, ink);

  const size = parseFloat(getComputedStyle(ink).fontSize);
  const cell = (size / 11) % 2 === 0 ? 2 : size / 11; // 2px cells, but 33px text only lines up with 3px ones
  const W = box.offsetWidth;
  const H = box.offsetHeight;
  const o = box.getBoundingClientRect();

  // Where the browser put each letter
  const range = document.createRange();
  const glyphs = [];
  const texts = document.createTreeWalker(ink, NodeFilter.SHOW_TEXT);
  while (texts.nextNode()) {
    const text = texts.currentNode;
    for (let i = 0; i < text.length; i++) {
      if (!text.data[i].trim()) continue;
      range.setStart(text, i);
      range.setEnd(text, i + 1);
      const b = range.getBoundingClientRect();
      glyphs.push([text.data[i], b.left - o.left, b.top - o.top + size]); // the font's ascent is exactly one em
    }
  }
  if (!glyphs.length) return;
  range.selectNodeContents(ink);
  const q = range.getBoundingClientRect();
  const middle = (q.left + q.right) / 2 - o.left;
  const dx = mirrored ? middle : W - middle;
  const dy = H - ((q.top + q.bottom) / 2 - o.top);

  // Line the cells up with the pixels of the letters
  const ox = (glyphs[0][1] % cell) - cell;
  const oy = (glyphs[0][2] % cell) - cell;
  const w = Math.ceil((W - ox) / cell);
  const h = Math.ceil((H - oy) / cell);
  canvas.width = w;
  canvas.height = h;
  Object.assign(canvas.style, {
    left: `${ox}px`,
    top: `${oy}px`,
    width: `${w * cell}px`,
    height: `${h * cell}px`,
  });
  const context = canvas.getContext("2d", { willReadFrequently: true });
  context.font = `${size / cell}px "Departure Mono"`;
  for (const [letter, x, y] of glyphs)
    context.fillText(
      letter,
      Math.round((x - ox) / cell),
      Math.round((y - oy) / cell)
    );
  const image = context.getImageData(0, 0, w, h);
  const a = image.data;

  // How bright each pixel should be, from 0 to 1. Walk along lines that run in the shadow's direction and remember
  // the last letter pixel on each. The shadow starts dark and lifts as it runs away from the letters.
  const flat = dx >= dy;
  const m = flat ? dy / dx : dx / dy;
  const long = flat ? w : h;
  const wide = flat ? h : w;
  const shift = Math.ceil(m * long);
  const last = new Float64Array(wide + shift + 2).fill(-1e9);
  const end = (flat ? dx : dy) / cell;
  const tone = new Float32Array(w * h);
  const shade = new Uint8Array(w * h);
  for (let i = 0; i < long; i++)
    for (let j = 0; j < wide; j++) {
      const x = flat ? i : j;
      const y = flat ? j : i;
      const n = y * w + (mirrored ? w - 1 - x : x);
      const line = Math.round(j - m * i) + shift;
      if (a[n * 4 + 3] > 127) last[line] = i;
      shade[n] = last[line] >= 0 ? 1 : 0;
      tone[n] = shade[n]
        ? 0.1 + 0.3 * Math.min(1, (i - last[line]) / end)
        : 0.6 - (0.16 * x) / w - (0.2 * y) / h;
      if (kind === "about") tone[n] *= 0.84; // small white text sits on this one, so keep the light low
    }

  const area = (element) => {
    const b = element.getBoundingClientRect();
    return [
      (b.left - o.left - ox) / cell,
      (b.right - o.left - ox) / cell,
      (b.top - o.top - oy) / cell,
      (b.bottom - o.top - oy) / cell,
    ];
  };

  // Behind the list of posts, settle the shadow on one flat color. On phones the list reaches past the shadow, so
  // settle the red there too.
  const news = box.querySelector("[data-news]");
  if (news) {
    const soft = 60 / cell;
    let [L, R, T, B] = area(news);
    L -= 4;
    R += 4;
    T -= 2;
    B += 2;
    for (
      let y = Math.max(0, Math.floor(T - soft));
      y < Math.min(h, B + soft);
      y++
    )
      for (
        let x = Math.max(0, Math.floor(L - soft));
        x < Math.min(w, R + soft);
        x++
      ) {
        const n = y * w + x;
        const far =
          Math.hypot(Math.max(L - x, 0, x - R), Math.max(T - y, 0, y - B)) /
          soft;
        const rest = shade[n] ? 0.25 : 0.5;
        if (far < 1 && (shade[n] || W < 600))
          tone[n] = rest + (tone[n] - rest) * far;
      }
  }

  // Keep the light off the menu, so its small white text stays readable
  const menu = box.querySelector("[data-menu]");
  if (menu) {
    const soft = 90 / cell;
    let [L, R, T, B] = area(menu);
    L -= 6;
    R += 6;
    for (let y = 0; y < Math.min(h, B + soft); y++)
      for (let x = Math.max(0, Math.floor(L - soft)); x < w; x++) {
        const far =
          Math.hypot(Math.max(L - x, 0, x - R), Math.max(T - y, 0, y - B)) /
          soft;
        const n = y * w + x;
        if (far < 1) tone[n] = Math.min(tone[n], 0.47 + 0.15 * far);
      }
  }

  for (let y = 0, n = 0; y < h; y++)
    for (let x = 0; x < w; x++, n++) {
      const c = colors[a[n * 4 + 3] > 127 ? 4 : step(tone[n], x, y)];
      a[n * 4] = c[0];
      a[n * 4 + 1] = c[1];
      a[n * 4 + 2] = c[2];
      a[n * 4 + 3] = 255;
    }
  context.putImageData(image, 0, 0);
}

const boxes = document.querySelectorAll("[data-pixels]");
const codes = document.querySelectorAll("[data-code] pre");
document.fonts.load('66px "Departure Mono"').then(() => {
  const watch = new ResizeObserver((entries) => {
    for (const { target } of entries)
      target.matches("pre") ? drawCode(target) : drawBox(target);
  });
  // Draws each one shortly before it scrolls into view. Doing them all at once holds up the page on long tutorials.
  const near = new IntersectionObserver(
    (entries) => {
      for (const { isIntersecting, target } of entries) {
        if (!isIntersecting) continue;
        near.unobserve(target);
        watch.observe(target);
      }
    },
    { rootMargin: "50% 0px" }
  );
  for (const element of [...boxes, ...codes]) near.observe(element);
});
