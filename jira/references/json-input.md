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

A create that fails with "<Field name> is required" names a required custom field by its display name, but `additionalAttributes` needs its `customfield_*` ID.

1. Do the login and site check in the twg reference linked from SKILL.md.
2. Run `twg jira workitem field create-metadata --space ABC --type Task` with that reference's standard flags. It lists each custom field on the create screen with its ID, name, `required` flag, and any allowed values.
3. Shape the value by the field's `schema.custom` type. A `textarea` takes an ADF doc, a `userpicker` takes `{"accountId": "..."}`, and a select takes `{"value": "..."}`. If you are unsure, view the field on a ticket that has it filled in: `acli jira workitem view KEY --fields customfield_10001 --json`.

If `twg` is not available, run `scripts/custom-field-values.sh PROJECT TYPE` instead. It lists the custom fields filled in on the 15 most recent tickets of that type, with a sample value for each. Pick the field whose samples match the name.

If you still have no clear match, stop and ask the user for the field ID or to fill in the field in the web UI. Never find the ID by trying create calls with candidate IDs, because a probe that passes creates a real ticket holding the probe value.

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

`workitem edit --from-json <file> --yes --json` accepts `issues`, `summary`, `type`, `assignee`, ADF `description`, `labelsToAdd`, and `labelsToRemove`. It does not accept `additionalAttributes`, `reporter`, or `parentIssueId`. To edit priority, parent, or custom fields, use `twg` (SKILL.md section 5).

## Bulk links

`workitem link create --from-json <file> --yes` takes a bare array:

```json
[{"outwardIssue": "ABC-123", "inwardIssue": "ABC-456", "type": "Blocks"}]
```

## ADF

Use ADF only for rich formatting such as headings, lists, code blocks, or mentions. A `--description-file` or `--body-file` holding ADF must contain a single `{"type": "doc", "version": 1, "content": [...]}` object. For comments with ADF, `workitem comment update` takes `--body-adf`.
