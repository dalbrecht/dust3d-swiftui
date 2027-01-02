#!/bin/zsh
# Tests and builds the site, and publishes mote3d.donalbrecht.com.
# "./site/publish.sh check" stops before publishing, and works on any branch.
set -e
cd "${0:A:h}"
# Only what is on GitHub's master goes public, never a branch or an unsaved change.
if [[ $1 != check ]]; then
  git fetch -q origin master
  [[ -z $(git status --porcelain -- . ../brand ../CHANGELOG.md) ]] || { echo "Commit or remove your changes to the site first." >&2; exit 1 }
  [[ $(git rev-parse HEAD) == $(git rev-parse FETCH_HEAD) ]] || { echo "Publish from the latest master." >&2; exit 1 }
fi
pnpm install --frozen-lockfile --ignore-scripts
pnpm test
rm -rf dist
CI=1 pnpm build
# public/_headers blocks inline scripts, so a page that has one would be broken.
if grep -rhoE --include='*.html' '<script[^>]*>' dist | grep -v ' src='; then echo "A page has an inline script." >&2; exit 1; fi
if [[ $1 == check ]]; then pnpm exec wrangler deploy --dry-run; else pnpm exec wrangler deploy; fi
