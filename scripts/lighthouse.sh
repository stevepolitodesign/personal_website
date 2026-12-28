#!/bin/bash
# Checks the built site's Lighthouse scores. See scripts/lighthouse/run.mjs.
# Lighthouse has its own package.json because it needs a newer Node than Netlify
# may use, and Netlify installs everything in the main one.
set -euo pipefail
cd "$(dirname "$0")/.."

yarn --cwd scripts/lighthouse install --frozen-lockfile --silent
node scripts/lighthouse/run.mjs "$@"
