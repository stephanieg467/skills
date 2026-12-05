#!/usr/bin/env bash
# Pins one review round's target: the net change from the merge-base of
# <base> and HEAD to the working tree (committed, staged, and unstaged
# tracked changes as one diff), plus untracked files.
#
# Usage: review-scope.sh <base> <diff-file>
#   <base>       The fixed point in round 1; the printed base SHA afterwards.
#   <diff-file>  Where to write the tracked diff. Keep it outside the repo.
# Prints the base SHA, the commits since it, and the untracked files
# (repo-relative). Exits 2 if <base> does not resolve to a commit.

set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: review-scope.sh <base> <diff-file>" >&2
  exit 2
fi
if ! git rev-parse --verify --quiet "$1^{commit}" >/dev/null; then
  echo "Fixed point '$1' does not resolve to a commit." >&2
  exit 2
fi

base=$(git merge-base "$1" HEAD)
git diff --no-color --no-ext-diff "$base" >"$2"

echo "base: $base"
echo "commits:"
git log --oneline "$base..HEAD"
echo "untracked:"
git ls-files --others --exclude-standard --full-name
