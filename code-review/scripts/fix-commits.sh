#!/usr/bin/env bash
# Commits and pushes review fixes without touching changes that were already
# there before the review.
#
# Usage: fix-commits.sh snapshot <baseline-file>
#          Before any fix, lists every file with uncommitted changes.
#        fix-commits.sh commit <baseline-file> <message-file> <path>...
#          Commits only the given repo-relative files. Other staged changes
#          stay staged.
#        fix-commits.sh push
#          Pushes the current branch. Never forces, and never pushes to the
#          remote's default branch.
#
# Keep the baseline and message files outside the repo and give absolute paths.
# Exits 3 when a safety rule stops the commit or push, 2 on wrong usage, and
# otherwise with Git's own exit code.

set -euo pipefail

usage() {
  sed -n '5,13s/^# \{0,1\}//p' "$0" >&2
  exit 2
}

refuse() {
  echo "$1" >&2
  exit 3
}

current_branch() {
  git symbolic-ref --quiet --short HEAD || refuse "Not $1: HEAD is detached."
}

snapshot() {
  {
    git diff --name-only --no-renames HEAD
    git diff --name-only --no-renames --cached
    git ls-files --others --exclude-standard
  } | sort -u >"$1"
}

commit() {
  local baseline=$1 message=$2 path
  shift 2
  [[ -f $baseline ]] || refuse "Not committed: baseline '$baseline' not found."
  [[ -f $message ]] || refuse "Not committed: message file '$message' not found."
  current_branch committed >/dev/null

  for path in "$@"; do
    [[ ! -d $path ]] || refuse "Not committed: '$path' is a directory. List its files."
    ! grep -Fxq -- "$path" "$baseline" ||
      refuse "Not committed: '$path' already had uncommitted changes before the review."
  done

  # New files must be staged before `commit --only` accepts them.
  git add -- "$@"
  if ! git commit --quiet --only -F "$message" -- "$@"; then
    git reset --quiet -- "$@"
    refuse "Not committed: git commit failed. The fixes are still in the working tree."
  fi
  git log -1 --format='committed %h %s'
}

push() {
  local branch remote default target
  branch=$(current_branch pushed)
  remote=$(git config "branch.$branch.pushRemote" ||
    git config "branch.$branch.remote" || echo origin)
  # "." means the branch tracks another local branch.
  [[ $remote != . ]] || remote=origin

  # Ask the remote, because the local origin/HEAD can be missing or stale.
  default=$(git ls-remote --symref "$remote" HEAD </dev/null |
    sed -n 's@^ref: refs/heads/\(.*\)\tHEAD$@\1@p')
  [[ -n $default ]] || refuse "Not pushed: could not read the default branch of '$remote'."
  [[ $branch != "$default" ]] || refuse "Not pushed: '$branch' is the default branch."

  # A feature branch can track the default branch it was created from. Push it
  # under its own name then.
  target=$(git config "branch.$branch.merge" | sed 's@^refs/heads/@@' || true)
  if [[ -z $target || $target == "$default" || $(git config "branch.$branch.remote") == . ]]; then
    target=$branch
  fi

  git push "$remote" "HEAD:refs/heads/$target" </dev/null
  echo "pushed $branch to $remote $target"
}

[[ $# -ge 1 ]] || usage
action=$1
shift
cd "$(git rev-parse --show-toplevel)"

# Nobody is there to answer a password prompt, so fail instead of hanging.
export GIT_TERMINAL_PROMPT=0
# Treat paths as plain names, so a "*" or non-ASCII file name matches itself.
export GIT_LITERAL_PATHSPECS=1
git() { command git -c core.quotePath=false "$@"; }

case "$action:$#" in
  snapshot:1) snapshot "$1" ;;
  commit:[012]) usage ;;
  commit:*) commit "$@" ;;
  push:0) push ;;
  *) usage ;;
esac
