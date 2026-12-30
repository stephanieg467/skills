# twg commands for tasks acli cannot do

`twg` is Atlassian's Teamwork Graph CLI. Use it only for the tasks below; `acli` stays the default for everything else.

## Contents

- Before the first twg command
- Reads
- Ticket writes
- Filters, dashboards, versions, and components
- Gotchas

## Before the first twg command

1. Run `TWG_AGENT_DEFAULTS=1 twg auth profile list -o json --output-summary none`.
   - If `twg` is not found, tell the user, point them to https://developer.atlassian.com/cloud/twg-cli/getting-started/installation/, and offer the web UI.
   - If `profiles` is empty, or a later command fails with `AUTH_REQUIRED`, tell the user they can run `! twg login` themselves, and offer the web UI. Never run `twg login` or `twg setup`, and never handle a token. An empty list still exits 0, so check the output, not the exit code.
2. Compare the `site` of the default profile (its ID is under `defaults`) with the site from `acli jira auth status`. If they differ, stop and ask the user which site they mean. `twg` has its own login, so an `acli` site switch does not carry over.
3. Pass that site on every command, as below. `--site` overrides the saved default, so a write cannot land on another site.

Every command below is short for:

```sh
TWG_AGENT_DEFAULTS=1 twg <command> --site <site> -o json --output-summary none
```

`--output-summary none` prints the full JSON. Without it, twg prints a summary and saves the payload to a file under `/tmp/twg/`. Some reads are large, so keep the `--select <paths>` shown below.

For exact syntax, run `twg help describe "<command>"`. It marks writes with `"access":"mutation"`.

## Reads

| Task | Command |
|---|---|
| Download an attachment | `jira workitem attachment download --attachment-id <id> --output-path <file>`; get the ID from `acli jira workitem attachment list`. |
| Work logs | `jira workitem worklog query --issue-id KEY` |
| Valid transitions | `jira workitem transitions query --id KEY` |
| Fields a transition requires | `jira workitem transition --id KEY`. Without `--transition-id` this only reads. |
| Issue types in a project | `jira workitem types query --project ABC` |
| Custom fields when creating a ticket | `jira workitem field create-metadata --space ABC --type Task` |
| Fields when editing a ticket | `jira workitem field update-metadata --id KEY --include-system-fields --select data.fields.id,data.fields.name,data.fields.required,data.fields.schema.custom` |
| Linked merge or pull requests | `context jira workitem KEY --relationships jira_work_item_links_external_pull_request` |
| Versions in a project | `jira space versions query --key ABC --select data.versions.id,data.versions.name,data.versions.released` |
| Components in a project | `jira space component query --key ABC` |

## Ticket writes

These follow the write loop in SKILL.md.

| Task | Command |
|---|---|
| Upload attachments | `jira workitem attachment upload --issue-id KEY --file <path>`; repeat `--file` for more. |
| Add a watcher | `jira workitem watcher add --id KEY --watcher-id ari:cloud:identity::user/<account-id>` |
| Log work | `jira workitem worklog add --issue-id KEY --time-spent '1h 30m' --comment '<text>' --comment-format plain` |
| Correct or delete a work log | `jira workitem worklog update --issue-id KEY --id <worklog-id> --time-spent 2h`, `jira workitem worklog delete --issue-id KEY --id <worklog-id> --yes` |
| Move tickets into a sprint | `jira sprint workitems add --sprint-id <id> KEY [KEY...]` (at most 50) |
| Move a ticket to a scrum board's backlog | `jira workitem update --id KEY --sprint none` |
| Edit fields | `jira workitem update --id KEY` with the flags below |
| Transition with required fields | `jira workitem transition --id KEY --transition-id <id> --field 'Resolution=Done'` |

Jira accepts a field in `workitem update` only if it is on that ticket's edit screen, and some projects leave out due date, story points, and estimates. Run the edit-fields read above first. If the field is not listed, tell the user and offer the web UI.

Flags for `workitem update`:

- `--priority High`
- `--due-date 2026-11-30`
- `--parent ABC-100`
- `--add-components`, `--remove-components`
- `--add-fix-versions`, `--remove-fix-versions`
- `--story-points 3`
- `--original-estimate '1d 2h'`, `--remaining-estimate 4h`
- `--field customfield_10001=<value>` for any other field, or `--fields-json-input <file>` for long or structured values

`--due-date`, `--parent`, `--sprint`, and both estimates accept `none` to clear the value.

Do not combine a field edit with `--status` or `--comment` in one `update`. If the command fails partway, it is hard to tell which parts landed.

## Filters, dashboards, versions, and components

| Task | Command |
|---|---|
| Create a filter | `jira filter create --name '<n>' --jql '<jql>'` |
| Delete a filter | `jira filter delete --id <id> --yes` |
| Create or copy a dashboard | `jira dashboard create --name '<n>' --share-permissions-json '[]' --edit-permissions-json '[]'`, or `jira dashboard copy --id <id>` with the same flags |
| Update a dashboard | `jira dashboard update --id <id> --name '<n>'` |
| Delete a dashboard | `jira dashboard delete --id <id> --yes` |
| Dashboard gadgets | `jira dashboard gadget query`, `add`, `update`, or `delete` |
| Create a version | `jira space version create --key ABC --name '<n>' --release-date 2026-11-30` |
| Release or archive a version | `jira space version update --id <id> --released true` or `--archived true` |
| Delete a version | `jira space version delete --id <id> --move-fix-issues-to <version-id>` |
| Merge a version into another | `jira space version merge --id <id> --move-issues-to <version-id>`; this deletes the `--id` version. |
| Create or update a component | `jira space component create --key ABC --name '<n>'`, `jira space component update --id <id> --name '<n>'` |
| Delete a component | `jira space component delete --id <id> --move-issues-to <component-id>` |

Before deleting or merging a version or component, run `jira space version counts` or `jira space component counts` and show the user how many tickets use it.

## Gotchas

- `--components`, `--fix-versions`, and `--labels` replace the whole list. Use the `--add-*` and `--remove-*` flags unless the user asked for a replacement.
- `--description` and `--comment` are read as HTML by default. Edit descriptions and comments with `acli`, and pass `--comment-format plain` for work logs.
- A rich-text custom field (`textarea` in its metadata) needs an ADF document. `--field` does not convert plain text to ADF.
- If a transition requires a field the user did not mention, such as Resolution, ask for the value. "Cancel this ticket" does not say which resolution they want.
- `context jira workitem KEY` without `--relationships` returns ranked suggestions. They include merge requests from related tickets and can miss ones linked to this ticket.
- `watcher add` help describes `--id` as a "Watches field value ID or ARI" but its examples elsewhere use a key. If it rejects the key, report that and offer the web UI.
- `sprint workitems add` takes a ticket out of any other open sprint.
- Version and component deletes, `version merge`, and `workitem update` have no `--yes` flag in their help, so expect them to run as soon as you call them.
