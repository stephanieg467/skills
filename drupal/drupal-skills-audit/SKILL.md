---
name: drupal-skills-audit
description: Audits whether the Drupal skills installed in the current project still agree with Drupal core change records for the project's locked core version, drupal/coder, and phpstan-drupal, checking each claim against the project's core source, and reports what is outdated, wrong, or missing. Read-only; it changes no files and updates no Composer packages.
disable-model-invocation: true
---

# Drupal skills audit

Checks the Drupal skills this project uses against the Drupal versions it runs, and reports every rule that is outdated, wrong, or missing. It is read-only: do not edit skill files, project files, or Composer dependencies. Fixes are made later in the skills repository and installed with `npx skills`.

Run everything from the project root (the directory with `composer.lock`).

## 1. Find the skills to audit

- The skills from this collection are the `skills-lock.json` entries whose `source` is `stephanieg467/skills`, excluding non-Drupal ones such as `jira`. Their files are in `.agents/skills/<name>/`.
- Also audit `~/.agents/skills/testing-standards/references/drupal.md`, which is installed for the user rather than the project.

Compare each entry's `commit` with `git ls-remote https://github.com/stephanieg467/skills HEAD`. If they differ, tell the user to run `npx skills update -p` first, because the audit would otherwise report problems that are already fixed.

## 2. Collect the upstream changes

Save the list to a file instead of reading it whole; it has about a thousand lines:

```bash
<skill-dir>/scripts/upstream-changes.sh > /tmp/drupal-upstream.tsv
```

Its first line gives the locked versions of `drupal/core`, `drupal/coder`, and `mglaman/phpstan-drupal`. The sections are core change records from 10.3 up to the locked core, change records for later versions, and linter releases up to the locked versions. The script's header comment shows how to read the full text of one entry.

## 3. Check what the skills claim

For each class, method, service ID, hook, attribute, Drush command, and version boundary the skills name, confirm it against `web/core` (or `vendor/` for Drush and the linters):

- It exists in the locked version.
- It is not deprecated there. Search its definition for `@deprecated` and `E_USER_DEPRECATED`.
- A version boundary in the skill, such as "OOP hooks require 11.1", matches the change record or the code.

## 4. Look for changes the skills miss

Grep the core change records in range for the topics the skills cover: hooks, plugins and attributes, services, forms, render arrays, caching, config, entities, JSON:API, translation, Twig, recipes, Drush, PHPUnit test bases, and static analysis. For each match, read its text and compare it with the rule that owns the topic. It is a finding only if following the current skill would now give wrong or deprecated code on this project's core.

For drupal/coder and phpstan-drupal, read the release notes in range and compare them with drupal-knowledge's `references/static-checks.md`.

List change records for later versions only if they invalidate a current rule; they become findings when the project upgrades.

## 5. Report

Use this structure. Omit empty sections.

```markdown
# Drupal skills audit: <project>, core <version>

Audited: <skill names and installed commits from skills-lock.json>

## Outdated or wrong
- `<skill>/<file>`: "<rule as written>"
  - Now: <what is true on the locked version>
  - Source: <change record URL>; core: `<path>:<line>`

## Missing
- <topic>: <the rule the skills should state>, owned by `<skill>/<file>`
  - Source: <change record URL>; core: `<path>:<line>`

## Changes on upgrade
- <version>: <change> affects `<skill>/<file>` (<URL>)
```

Each finding needs both a source URL and a core path; drop any claim you could not confirm in core and say so.

## Gotchas

- drupal.org HTML pages, including `/list-changes/drupal`, answer `curl` and web fetches with HTTP 406. Use the api-d7 JSON that `upstream-changes.sh` uses.
- A change record's version field is free text. The script takes the lowest version it names, because "12.0.0, 11.6.0" means the change was backported to 11.6. It leaves out records that name no version, such as "11.x" or "Main (TBD)".
