# JSON input for acli jira

Each command has its own schema. Generate the template for the exact command first and adapt it; do not reuse one command's shape for another.

```sh
acli jira workitem create --generate-json        # single create
acli jira workitem create-bulk --generate-json   # bulk create
acli jira workitem edit --generate-json          # edit
acli jira workitem link create --generate-json   # bulk links
```

`--generate-json` prints to stdout. Redirect it to a file under `$HOME/.cache/jira-skill/` when you need one.

## Single create with custom fields

Use `workitem create --from-json <file> --json`. Custom field values go in `additionalAttributes`, and so does priority, which has no create flag: `"priority": {"name": "High"}`.

### Find a custom field's ID

A create that fails with "<Field name> is required" names a required custom field by its display name. acli cannot map a display name to its `customfield_*` ID: there is no field list command, and `--fields` takes only IDs. Find the ID from tickets that already have the field filled in:

1. Run `scripts/custom-field-values.sh PROJECT TYPE`. It lists the custom fields filled in on the 15 most recent tickets of that type, with a sample value for each.
2. Pick the field whose sample values match the name. For example, a required "Acceptance Criteria" field shows as an ADF doc filled in on nearly every recent ticket.
3. Use the sample value's shape for your own value: ADF doc, number, `{"value": "..."}` option, and so on.

A single ticket is not enough. Jira leaves empty fields out of the response, and a field made required recently is empty on older tickets.

If no recent ticket has a likely match, stop and ask the user for the field ID or to fill in the field in the web UI. Never find the ID by trying create calls with candidate IDs, because a probe that passes creates a real ticket holding the probe value.

```json
{
  "projectKey": "ABC",
  "type": "Task",
  "summary": "Investigate login failure",
  "description": {
    "type": "doc",
    "version": 1,
    "content": [
      {"type": "paragraph", "content": [{"type": "text", "text": "Reproduction steps"}]}
    ]
  },
  "labels": ["triage"],
  "assignee": "user@example.com",
  "parentIssueId": "ABC-100",
  "additionalAttributes": {"priority": {"name": "High"}, "customfield_10001": 50}
}
```

`description` is ADF here, not plain text.

## Bulk create

Use `workitem create-bulk --from-json <file> --yes`. The top level is an object with an `issues` array, and the keys differ from single create: `issueType`, not `type`, and `label`, not `labels`.

```json
{
  "issues": [
    {
      "summary": "Investigate login failure",
      "projectKey": "ABC",
      "issueType": "Bug",
      "label": ["triage"],
      "assignee": "user@example.com"
    }
  ]
}
```

For plain tickets without custom fields, `workitem create-bulk --from-csv <file> --yes` is simpler. Its columns are `summary, projectKey, issueType, description, label, parentIssueId, assignee`.

1. Create one ticket from the file first and verify it with `workitem view`.
2. Then run the rest. Bulk create has no JSON output, so verify with `workitem search --jql 'project = ABC AND created >= -10m' --json`.

## Edit

`workitem edit --from-json <file> --yes --json` accepts `issues`, `summary`, `type`, `assignee`, ADF `description`, `labelsToAdd`, and `labelsToRemove`. It does not accept `additionalAttributes`, `reporter`, or `parentIssueId`.

## Bulk links

`workitem link create --from-json <file> --yes` takes a bare array:

```json
[{"outwardIssue": "ABC-123", "inwardIssue": "ABC-456", "type": "Blocks"}]
```

## ADF

Use ADF only for rich formatting such as headings, lists, code blocks, or mentions. A `--description-file` or `--body-file` holding ADF must contain a single `{"type": "doc", "version": 1, "content": [...]}` object. For comments with ADF, `workitem comment update` takes `--body-adf`.
