#!/usr/bin/env bash
# Updates the installed copies of this repo's skills: global first, then each project under ~/Projects.
set -uo pipefail

export NO_COLOR=1
export SKILLS_SOURCE=stephanieg467/skills

# --source keeps third-party skills untouched, so --bypass-audit only ever applies to this repo's skills.
update_skills() {
  local scope=$1 dir=$2 output status
  output=$(cd "$dir" && npx --yes skills update "$scope" --yes --source "$SKILLS_SOURCE" --bypass-audit 2>&1 </dev/null)
  status=$?
  printf '== %s (%s)\n%s\n\n' "$dir" "$scope" "$output"
  return "$status"
}
export -f update_skills

failed=0
update_skills --global "$HOME" || failed=1

find "$HOME/Projects" \( -name node_modules -o -name vendor \) -prune -o \
  -name skills-lock.json -exec grep -qF "\"$SKILLS_SOURCE\"" {} \; -printf '%h\0' |
  xargs -0 -r -n1 -P4 bash -c 'update_skills --project "$1"' _ || failed=1

exit "$failed"
