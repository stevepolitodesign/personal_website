# Reviewing this site

This is a public blog, and merging to `main` publishes it. Nobody looks at the
site between the merge and the readers.

## Important

Only call something important if it would do one of these:

- Break the build, or make a published page, image, link or feed entry disappear
  or change without the pull request saying so.
- Change a URL without a line in `_redirects`.
- Break the contact form. Netlify finds it by `name="contact"` and
  `data-netlify="true"`, so losing either one drops messages silently.
- Put a secret, or a file that isn't part of the site, in the repository or on the
  published site.
- Make a check weaker: a test that is skipped, removed or loosened, a changed
  acceptance baseline, or a step dropped from `scripts/check.sh`, CI or the hook.

Look hardest at `_redirects`, `_config.yml`, `_plugins/`, `lib/`, `contact.md`,
`Gemfile`, `Gemfile.lock`, `.tool-versions`, `.ruby-version`, `.github/` and
`.claude/`.

## Evidence

Give a file and line for every finding, and say what a reader or the build would
hit. For a behavior claim, point to the line that causes it. If you can't, leave
the finding out.

## Skip

- Anything `scripts/check.sh` already checks: Ruby style, broken images, missing
  meta data and social images.
- Code samples inside `_posts/`. Old posts show how things were done then.
- Wording and tone in posts, unless a sentence is wrong or a link is broken.

Report at most five nits. If there are more, give the number and stop.
