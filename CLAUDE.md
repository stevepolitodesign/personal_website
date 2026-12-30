# Working on this site

Run `bash scripts/check.sh` before you call something done. It lints, builds the
site from scratch, runs the tests and fails if any page scores below 100 in
Lighthouse. CI runs the same script. It needs Chrome and takes several minutes.

To check only some pages of the site it built, give their paths to Lighthouse,
such as `bash scripts/lighthouse.sh /contact`.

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
