# Working on this site

Run `bash scripts/check.sh` before you call something done. It lints, builds the
site from scratch and runs the tests, and CI runs the same script. It needs Chrome.

After that, run `node scripts/lighthouse.mjs`. It fails if any page in the built
site scores below 100, takes a few minutes, and is a separate step in CI. Give it
paths, such as `/contact`, to check only those pages.

- Merging to `main` publishes the site through Netlify, so leave merging to Steve.
- After adding a post, page, tag or category, commit the new image in
  `assets/images/open-graph/`. The test build creates it, but Netlify's
  production build doesn't, so without it the social preview is broken.
- After changing a title, delete its image in that folder and run the checks
  again. Existing images are never regenerated, so the old title would stay.
- When you add a file or folder at the top level that isn't part of the site, add
  it to `exclude` in `_config.yml`. Jekyll publishes everything else.
- When a URL changes, add a line to `_redirects` and to `test_redirects`, because
  other sites link to these pages.
