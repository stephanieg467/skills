#!/usr/bin/env bash
# Lists the upstream changes a Drupal project's skills must agree with:
# Drupal core change records from 10.3 up to the project's locked core, those
# for newer versions, and drupal/coder and mglaman/phpstan-drupal releases up
# to the locked versions. Output is tab-separated: date, version, title, URL.
#
# Run from the project root (the directory with composer.lock).
#
# drupal.org HTML pages answer curl with 406, so this uses its api-d7 JSON.
# Read the text of one entry (change records keep it in field_description,
# releases in body) with:
#   curl -s https://www.drupal.org/api-d7/node/<nid>.json | jq -r '(.field_description.value? // .body.value)'
#
# Requires: curl, jq.
set -euo pipefail

[[ -f composer.lock ]] || { echo "No composer.lock here. Run from the Drupal project root." >&2; exit 1; }

locked() {
  jq -r --arg n "$1" '(.packages + .["packages-dev"])[] | select(.name == $n) | .version' composer.lock
}
core="$(locked drupal/core)"
coder="$(locked drupal/coder)"
phpstan="$(locked mglaman/phpstan-drupal)"
[[ -n "$core" ]] || { echo "drupal/core is not in composer.lock." >&2; exit 1; }
echo "# Locked: drupal/core $core, drupal/coder ${coder:-none}, mglaman/phpstan-drupal ${phpstan:-none}"

# The skills cover Drupal 10.3 and later. 10.3 development opened when 10.2.0
# shipped on 2023-12-15, so no record for 10.3+ predates that day.
FLOOR="10.3"
CUTOFF_TS=1702598400 # 2023-12-15T00:00:00Z
CORE_NID=3060
CODER_NID=105916
API="https://www.drupal.org/api-d7/node.json"

# Prints every entry created since the cutoff as JSON lines, newest first.
fetch_since_cutoff() {
  local query="$1" page=0 json
  while :; do
    json="$(curl -sf "$API?$query&sort=created&direction=DESC&limit=50&page=$page")" \
      || { echo "Request failed: $API?$query (page $page)" >&2; return 1; }
    jq -c --argjson c "$CUTOFF_TS" '.list[] | select((.created|tonumber) >= $c)' <<<"$json"
    jq -e --argjson c "$CUTOFF_TS" \
      '(.list | length) == 50 and ((.list[-1].created|tonumber) >= $c)' <<<"$json" >/dev/null || break
    page=$((page + 1))
  done
}

# jq helpers: "11.4.15" -> [11,4,15]; a change record's version is the lowest
# X.Y it names ("12.0.0, 11.6.0" was backported to 11.6). Records naming no
# version ("11.x", "Main (TBD)") are left out.
JQ_DEFS='
  def nums: [scan("[0-9]+") | tonumber];
  def minor: [scan("[0-9]+\\.[0-9]+") | split(".") | map(tonumber)] | min;
  def row($v): [(.created|tonumber|todate[0:10]), $v, .title, "https://www.drupal.org/node/\(.nid)"] | @tsv;
'

records="$(fetch_since_cutoff "type=changenotice&field_project=$CORE_NID&status=1")"

echo; echo "## Core change records, $FLOOR to $core (version = lowest version named)"
jq -r --arg floor "$FLOOR" --arg core "$core" "$JQ_DEFS"'
  ((.field_change_to // "") | minor) as $v
  | select($v != null and $v >= ($floor | nums) and $v <= ($core | nums | .[0:2]))
  | row(.field_change_to)' <<<"$records"

echo; echo "## Core change records for versions after $core (matter only when upgrading)"
jq -r --arg core "$core" "$JQ_DEFS"'
  ((.field_change_to // "") | minor) as $v
  | select($v != null and $v > ($core | nums | .[0:2]))
  | row(.field_change_to)' <<<"$records"

if [[ -n "$coder" ]]; then
  echo; echo "## drupal/coder releases up to $coder"
  fetch_since_cutoff "type=project_release&field_release_project=$CODER_NID&status=1" \
    | jq -r --arg l "$coder" "$JQ_DEFS"'select((.field_release_version|nums) <= ($l|nums)) | row(.field_release_version)'
fi

if [[ -n "$phpstan" ]]; then
  echo; echo "## mglaman/phpstan-drupal releases up to $phpstan (notes: gh release view <tag> -R mglaman/phpstan-drupal)"
  curl -sf "https://api.github.com/repos/mglaman/phpstan-drupal/releases?per_page=100" \
    | jq -r --arg l "$phpstan" --argjson c "$CUTOFF_TS" "$JQ_DEFS"'
        .[] | select((.published_at|fromdateiso8601) >= $c and (.tag_name|nums) <= ($l|nums))
        | [.published_at[0:10], .tag_name, .name, .html_url] | @tsv' \
    || echo "Request to api.github.com failed." >&2
fi
