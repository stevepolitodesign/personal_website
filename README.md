# 🤓 Steve Polito's Personal Site

[![CI](https://github.com/stevepolitodesign/personal_website/actions/workflows/ci.yml/badge.svg)](https://github.com/stevepolitodesign/personal_website/actions/workflows/ci.yml)

## 🚀 Set Up

```sh
bundle install
```

## 🛠 Local Development

```sh
bundle exec jekyll serve --livereload
```

## ✍️ Content Creation

### 📸 Open Graph Images

Open Graph images are automatically created for every page on the site. This
only works in a non-production environment since this task depends on Selenium
being installed. The content used for the Open Graph images is based on the
title of the page.

Existing images are never replaced. After changing how they look, delete the old
ones and build the site to create them again:

```sh
find assets/images/open-graph -name "*.png" -delete
JEKYLL_ENV=test bundle exec jekyll build
```

#### Additional Details

- [Create class to take screenshots][1]
- [Generate open graph images from page titles][2]

### 🔗 Linking to External Posts

Sometimes I write for other blogs, but I want to share my work on my personal
website. In these cases I simply add a `canonical_url` key to the front matter
of a blank post.

```yml
---
title: "Some title"
canonical_url: https://external.com/blog/example.html
---
```

#### Additional Details

- [Support rendering posts from other websites][3]

### 🗞 Introductions and Featured Posts

These keys in a post's front matter are optional:

```yml
---
title: "Introducing Top Secret"
excerpt: "Shown in big letters at the top of the post"
featured_line: "[PERSON_1] lives in [LOCATION_1]."
---
```

- `excerpt` is also the page's description. A post without one starts with its
  first paragraph.
- `featured_line` puts the post on the home page, with that line in huge letters.
  If several posts have one, the newest is used, so its `excerpt` is needed too.

### 🔍 Search

Every post, category and tag can be found with search. To add a page, put
`search: true` in its front matter.

`_plugins/search.rb` builds `/search.json`, and `assets/js/search.js` searches it
with [MiniSearch][6]. The command that made `assets/js/minisearch.js` is at the
top of that file.

## ✅ Tests and CI

### Test Suite

```sh
bundle exec rake
```

### CI

GitHub Actions runs `scripts/check.sh`, which lints Ruby, SCSS and Markdown, checks
the formatting, builds the site, runs the test suite and checks Lighthouse scores. Run
it locally before opening a pull request.

```sh
bash scripts/check.sh
```

### Lighthouse

Every page has to score 100 for Performance, Accessibility, Best Practices and
SEO. `scripts/check.sh` checks this last, using the site that it built. Posts that
redirect to another site are skipped.

```sh
bash scripts/lighthouse.sh                    # Every page
bash scripts/lighthouse.sh /contact /blog     # Only these pages
```

A page that scores below 100 is measured up to three times, because Performance
varies between runs. Set `LIGHTHOUSE_REPORTS` to a folder to keep the full
reports, which open in the [Lighthouse viewer][4].

A few old posts have a screenshot too small to look sharp on a phone. They are
listed in `scripts/lighthouse/run.mjs` and are only allowed to fail that one audit.

## 🎨 Design

`_fixtures/kitchen_sink.md` has every element that posts use, and is never
published. To see it at `/fixtures/kitchen_sink.html`, run:

```sh
JEKYLL_ENV=test bundle exec jekyll serve
```

- Departure Mono is drawn on an 11px grid, so only use it at 22, 33, 44, 55, 66 or
  88px. Other sizes blur it.
- `assets/js/pixels.js` draws the large dithered backgrounds, on the elements with
  `data-pixels`. The letters of those with `data-ink` cast the shadow. Without
  JavaScript, the backgrounds are flat colors.
- The small patterns are images in `assets/images/dither`, with one pixel for each
  dot. The `dither` mixin shows them at twice their size.

## 🧼 Linting

### Spelling

Run `yarn cspell .` to check the spelling in every file, or
`yarn cspell path/to/file` to check one. Code blocks, inline code and URLs in
Markdown files are skipped. It only knows words, not grammar, so it won't notice
"a" where "an" should be.

cspell needs Node 20.18 or later. It's an optional dependency, so that `yarn
install` skips it on an older Node instead of failing and blocking a deploy.

If it flags a word that's right, such as a name or a technical term:

- Add it to `.cspell-words.txt` to allow it everywhere.
- Add it under `overrides` in `.cspell.config.yaml` to allow it in one file.

### Standard

Run `bundle exec standardrb --fix` to fix any Ruby violations. This is currently
run as part of CI.

### Biome

[Biome][5] formats the SCSS, Markdown, YAML, JSON and JavaScript, and lints the
SCSS in `_sass`. It can't format Liquid.

```sh
yarn biome format           # Check every file, as CI does
yarn biome format --write   # Format them
yarn biome lint --error-on-warnings
```

There's also a pre-commit hook via `./husky/pre-commit` that formats the files
being committed.

Files in `_sass/components` have stricter rules, and the custom ones are in
`lib/biome`:

- `_post-card.scss` can only define `.post-card`, `.post-card__element`,
  `.post-card--modifier` and `.post-card__element--modifier`.
- Nest one level deep at most. At-rules such as `@media` don't count.
- Colors come from variables.
- No `@extend`, `!important`, IDs or element selectors.

Element styles, colors, type and spacing are in `_sass/base`. The tests fail if a
page uses a class that isn't in `_sass/components`, so there are no utility
classes. Use a layout component such as `container` instead.

### Markdown

Run `./bin/mdl path/to/markdown/file` to lint a specific file or files if using
glob pattern matching. To lint every Markdown file, as CI does, run:

```sh
./bin/mdl *.md _posts _fixtures .claude/skills
```

The rules are in `.mdl_style.rb`, along with why some are turned off. In files
with front matter, the reported line number is one less than the actual line.

## Issues

### ChromeDriver

The following error can be resolved by running `brew upgrade chromedriver`

```
4248000: session not created: This version of ChromeDriver only supports Chrome
version 110 (Selenium::WebDriver::Error::SessionNotCreatedError)
Current browser version is 115.0.5790.102 with binary path /Applications/Google
Chrome.app/Contents/MacOS/Google Chrome
```

[1]: https://github.com/stevepolitodesign/personal_website/commit/9d07b67204edbade29e6107da865905e6a504a13
[2]: https://github.com/stevepolitodesign/personal_website/commit/4f8fa9cac62ae8c374d92cdbf21805eeef4da6d9
[3]: https://github.com/stevepolitodesign/personal_website/commit/c7d43db794c9ef95e9c69a7127df438d296d3c8f
[4]: https://googlechrome.github.io/lighthouse/viewer/
[5]: https://biomejs.dev/
[6]: https://github.com/lucaong/minisearch
