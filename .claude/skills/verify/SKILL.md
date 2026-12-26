---
name: verify
description: Build and serve the site the way Netlify publishes it, and look at the pages a change affects. Use after changing posts, layouts, styles, plugins, gems or the Ruby version, and before saying a change works.
---

# Verify the site

The tests don't show you how a page looks. Do this as well as `scripts/check.sh`,
and after it, because the tests can stop a running Jekyll server.

1. Start the site in the background and keep its process ID. `production` matches
   what Netlify builds.

   ```sh
   JEKYLL_ENV=production bundle exec jekyll serve --port 4001 --no-watch -d /tmp/verify-site > /tmp/verify.log 2>&1 &
   echo $! > /tmp/verify.pid
   curl -sS --retry 30 --retry-delay 1 --retry-connrefused -o /dev/null -w "%{http_code}\n" http://localhost:4001/
   ```

   If this isn't 200, read `/tmp/verify.log`.

2. Check the pages your change affects. For layouts, styles, plugins, gems or
   Ruby, check at least `/`, `/blog.html`, a post with code, a tag page and
   `/contact.html`.

   ```sh
   curl -sS -o /dev/null -w "%{http_code}\n" http://localhost:4001/blog/agent-skills.html
   ```

3. Take a screenshot of each one and look at it. Compare it with the same page on
   https://stevepolito.design if you can reach it.

   ```sh
   google-chrome --headless --window-size=1280,2000 --screenshot=/tmp/verify.png http://localhost:4001/blog/agent-skills.html
   ```

4. Stop the server.

   ```sh
   kill "$(cat /tmp/verify.pid)"
   ```

Report which pages you looked at and what you saw. If you couldn't take a
screenshot, say so.
