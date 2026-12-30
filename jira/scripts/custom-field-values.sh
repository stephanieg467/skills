#!/usr/bin/env bash
# Lists the custom fields that recent tickets of one project and type have filled in,
# with a value preview, so a field named in an error ("Acceptance Criteria is required")
# can be matched to its customfield_* ID. acli has no command that maps names to IDs;
# this is the fallback for when twg, which does, is not available.
# Usage: custom-field-values.sh PROJECT [TYPE] [LIMIT]
# Needs: acli (authenticated), python3.
set -euo pipefail

project="${1:?Usage: custom-field-values.sh PROJECT [TYPE] [LIMIT]}"
type="${2:-}"
# 15 recent tickets is enough to see a field the team fills in routinely, and keeps the run short.
limit="${3:-15}"

jql="project = ${project}"
[[ -n "$type" ]] && jql+=" AND issuetype = \"${type}\""
jql+=" ORDER BY created DESC"

# `--fields key` alone returns null entries, so ask for summary; the key comes with it.
results=$(acli jira workitem search --jql "$jql" --fields summary --limit "$limit" --json)
keys=$(python3 -c 'import json,sys; print(" ".join(i["key"] for i in json.load(sys.stdin)))' <<<"$results")
if [[ -z "$keys" ]]; then
  echo "No tickets match: $jql" >&2
  exit 1
fi

for key in $keys; do
  acli jira workitem view "$key" --fields '*all' --json
done | python3 -c '
import json, sys
from collections import defaultdict

decoder = json.JSONDecoder()
text = sys.stdin.read()
seen = defaultdict(list)
total = 0
pos = 0
while pos < len(text):
    while pos < len(text) and text[pos].isspace():
        pos += 1
    if pos >= len(text):
        break
    item, pos = decoder.raw_decode(text, pos)
    total += 1
    for field, value in (item.get("fields") or {}).items():
        if field.startswith("customfield_") and value not in (None, "", [], {}):
            seen[field].append((item["key"], json.dumps(value)[:120]))

print(f"Custom fields filled in on {total} recent tickets (most-filled first):")
for field, hits in sorted(seen.items(), key=lambda kv: -len(kv[1])):
    key, preview = hits[0]
    print(f"{field}  {len(hits)}/{total}  e.g. {key}: {preview}")
'
