#!/bin/bash
# Everything that has to pass before a change can be merged.
# CI and the cloud Stop hook both run this script, so they can't disagree.
set -euo pipefail
cd "$(dirname "$0")/.."

for tool in ruby bundle yarn; do
  command -v "$tool" > /dev/null || { echo "check.sh: $tool is not installed" >&2; exit 1; }
done

echo "== Dependencies"
bundle check || bundle install
# The Jekyll build also runs yarn, but only if node_modules is missing, and it ignores failures
yarn install --frozen-lockfile

echo "== Lint"
bundle exec standardrb
yarn --silent prettier --check .
yarn --silent cspell --no-progress .
yarn --silent biome lint --error-on-warnings
bundle exec mdl *.md _posts _fixtures .claude/skills

echo "== Build and tests"
# Without this, tests could pass against a site built from older code
rm -rf _site .jekyll-cache .jekyll-metadata
bundle exec rake

echo "== Lighthouse"
bash scripts/lighthouse.sh

echo "== All checks passed"
