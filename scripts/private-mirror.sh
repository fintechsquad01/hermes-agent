#!/usr/bin/env bash
#
# private-mirror.sh — push this repository into a PRIVATE GitHub repo and wire
# up `upstream` so you can keep pulling updates from the open-source project.
#
# Why this exists: GitHub forks of a public repo are always public and cannot
# be flipped to private. The supported way to keep a private copy is to push
# into a brand-new private repository you own.
#
# Usage:
#   1. Create an EMPTY private repo on GitHub (do NOT add a README/.gitignore):
#        https://github.com/new  →  set visibility to Private
#   2. Run:
#        scripts/private-mirror.sh git@github.com:<you>/hermes-agent-private.git
#      (HTTPS URLs work too.)
#
# What it does:
#   - Verifies you're inside a git work tree.
#   - Adds your private repo as the `private` remote (or updates it).
#   - Adds the current `origin` as `upstream` (if not already set) so you can
#     `git fetch upstream && git merge upstream/main` to take updates.
#   - Mirror-pushes the current branch to the private repo.
#
# After running, set the private repo as your default push target with:
#   git remote set-url origin <private-url>     # optional
#
set -euo pipefail

PRIVATE_URL="${1:-}"

if [[ -z "${PRIVATE_URL}" ]]; then
  echo "error: missing private repo URL" >&2
  echo "usage: $0 <private-repo-url>" >&2
  echo "example: $0 git@github.com:you/hermes-agent-private.git" >&2
  exit 2
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "error: not inside a git repository" >&2
  exit 1
fi

current_branch="$(git rev-parse --abbrev-ref HEAD)"

# Preserve the public origin as `upstream` so updates remain pullable.
if git remote get-url upstream >/dev/null 2>&1; then
  echo "==> 'upstream' remote already set: $(git remote get-url upstream)"
elif git remote get-url origin >/dev/null 2>&1; then
  origin_url="$(git remote get-url origin)"
  git remote add upstream "${origin_url}"
  echo "==> added 'upstream' -> ${origin_url}"
else
  echo "==> no 'origin' remote found; skipping 'upstream' setup"
fi

# Point the `private` remote at your new private repo.
if git remote get-url private >/dev/null 2>&1; then
  git remote set-url private "${PRIVATE_URL}"
  echo "==> updated 'private' -> ${PRIVATE_URL}"
else
  git remote add private "${PRIVATE_URL}"
  echo "==> added 'private' -> ${PRIVATE_URL}"
fi

echo "==> pushing '${current_branch}' to private repo..."
git push -u private "${current_branch}"

cat <<EOF

Done. Your code now lives in the private repo:
  ${PRIVATE_URL}

Pull future updates from the open-source project with:
  git fetch upstream
  git merge upstream/main          # or: git rebase upstream/main

Push your private work with:
  git push private ${current_branch}

To make 'private' your default, optionally run:
  git remote rename origin public
  git remote rename private origin
EOF
