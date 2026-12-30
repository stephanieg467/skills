#!/usr/bin/env bash
# Commits and pushes review fixes without touching changes that were already
# there before the review.
#
# Usage: fix-commits.sh snapshot <baseline-file>
#          Saves dirty files here, and the starting HEAD in <baseline-file>.head.
#        fix-commits.sh commit <baseline-file> <message-file> <path>...
#          Commits only the given repo-relative files. Other staged changes
#          stay staged.
#        fix-commits.sh push <baseline-file>
#          Pushes the current branch only if its published tip was the starting
#          HEAD. Never forces or pushes to the remote's default branch.
#
# Keep the baseline and message files outside the repo and give absolute paths.
# Exits 3 when a safety rule stops the commit or push, 2 on wrong usage, and
# otherwise with Git's own exit code.
# Requires Bash, Git and GNU coreutils (sort, comm, timeout).
# Debian/Ubuntu: apt-get install git coreutils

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

# Git normalizes path aliases and quotes unusual names the same way on both sides.
changed_files() {
  {
    git diff --name-only --no-renames HEAD -- "$@"
    git diff --name-only --no-renames --cached -- "$@"
    git ls-files --others --exclude-standard -- "$@"
  } | sort -u
}

snapshot() {
  changed_files >"$1"
  git rev-parse HEAD >"$1.head"
}

commit() {
  local baseline=$1 message=$2 path overlap
  shift 2
  [[ -f $baseline ]] || refuse "Not committed: baseline '$baseline' not found."
  [[ -f $message ]] || refuse "Not committed: message file '$message' not found."
  current_branch committed >/dev/null

  for path in "$@"; do
    [[ ! -d $path ]] || refuse "Not committed: '$path' is a directory. List its files."
  done
  overlap=$(changed_files "$@" | comm -12 "$baseline" -)
  [[ -z $overlap ]] ||
    refuse "Not committed: already had uncommitted changes before the review: $overlap"

  # New files must be staged before `commit --only` accepts them.
  git add -- "$@"
  if ! git commit --quiet --only -F "$message" -- "$@"; then
    git reset --quiet -- "$@"
    refuse "Not committed: git commit failed or timed out. The fixes are still in the working tree."
  fi
  git log -1 --format='committed %h %s'
}

push() {
  local baseline=$1 start branch remote urls refs default published
  [[ -f $baseline.head ]] || refuse "Not pushed: '$baseline.head' not found."
  start=$(<"$baseline.head")
  branch=$(current_branch pushed)
  [[ $(git rev-parse HEAD) != "$start" ]] || refuse "Not pushed: the review made no commits."
  remote=$(git config "branch.$branch.pushRemote" ||
    git config remote.pushDefault ||
    git config "branch.$branch.remote" || echo origin)
  # "." means the branch tracks another local branch.
  [[ $remote != . ]] || remote=origin

  # The remote can be a plain URL, as `gh pr checkout` sets for a fork.
  urls=$(git remote get-url --push --all "$remote" 2>/dev/null || echo "$remote")
  [[ $urls != *$'\n'* ]] || refuse "Not pushed: '$remote' has several push URLs."

  # Ask the push URL, because it can differ from the fetch URL.
  refs=$(git ls-remote --symref "$urls" HEAD "refs/heads/$branch")
  default=$(sed -n 's@^ref: refs/heads/\(.*\)\tHEAD$@\1@p' <<<"$refs")
  [[ -n $default ]] || refuse "Not pushed: could not read the default branch of '$remote'."
  [[ $branch != "$default" ]] || refuse "Not pushed: '$branch' is the default branch."
  published=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1 }' <<<"$refs")
  [[ $published == "$start" ]] ||
    refuse "Not pushed: '$branch' on '$remote' is not at the starting HEAD. Publish or reconcile the branch yourself first."

  git push "$remote" "HEAD:refs/heads/$branch" || refuse "Not pushed: git push failed or timed out."
  echo "pushed $branch to $remote $branch"
}

[[ $# -ge 1 ]] || usage
action=$1
shift
cd "$(git rev-parse --show-toplevel)"

# Disable Git's terminal prompts; the deadline also bounds external helpers.
export GIT_TERMINAL_PROMPT=0
# Treat paths as plain names, so a "*" or non-ASCII file name matches itself.
export GIT_LITERAL_PATHSPECS=1
command -v timeout >/dev/null || refuse "GNU timeout is required; install GNU coreutils."
# Allow five minutes for hooks, then ten seconds for stalled helpers to stop.
git() { timeout -k 10 300 git -c core.quotePath=false "$@" </dev/null; }

case "$action:$#" in
  snapshot:1) snapshot "$1" ;;
  commit:[012]) usage ;;
  commit:*) commit "$@" ;;
  push:1) push "$1" ;;
  *) usage ;;
esac
