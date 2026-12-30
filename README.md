# Stephanie's AI Skills

These are the skills that I created myself and use on a daily basis. Copy and paste them if you must but they are meant to provide inspiration so that you can be inspired by them, and get ideas to create your own.
 
## Application Verification

- `create-verification-skill` discovers how an application runs, generates a project-local `verify-<app>` skill and feature map, and proves one journey end to end. It follows the target repository's skill-location convention and asks when ambiguous.
- `maintain-verification-skill` audits the generated skill against source and live behavior, correcting documentation and harness drift without changing product code.

`plan-implementation` plans relevant runtime journeys. `implement-plan` and fix-mode `code-review` run them and retain evidence instead of handing routine smoke checks to you. `implement-plan` asks before creating a missing verification skill; `code-review` never asks and reports runtime verification as blocked. Blocked verification is reported explicitly; read-only reviews remain read-only.

## From ticket to merge request

`decide-architecture` debates open questions with the other agent through `second-opinion`, asks you only what is yours to decide, and waits for one approval. It then follows `plan-implementation` and `orchestrate-implementation` up to an open merge request. This works in both Pi and Claude Code. In either one, Claude Opus writes the code, GPT-6.1 Sol reviews it in Pi, and Claude Haiku writes the merge request description. In Claude Code, the workers use your session's permissions, so start it in a mode that allows edits, commits, and pushes. Install these skills together with `understand-intent`, `implement-plan`, `code-review`, `pr-mr-description`, and `pi-subagent`. Pi also needs its `claude-agent-sdk` skill and the `claude-agents` extension, and each repo must be trusted in Pi. `code-review` runs its review axes on GPT. In Pi it uses `pi-subagents` and two agents you define yourself: `code-reviewer` and `spec-reviewer`. In Claude Code it runs one `pi` process per axis.

## Several projects, unattended

`/orchestrate-work <text | path>` takes tickets, descriptions, and colleagues' MRs across several projects and works through them while you are away. Code tasks end in an open MR, reviews end in posted comments, and the run ends with a short summary. The agents make the decisions you would normally be asked, and flag them. It never merges, deploys, or edits tickets.

It runs in Claude Code only, and only you can start it. Start the session in the folder that holds your repos, in a mode that never stops for permission. It uses the skills from the section above, plus `second-opinion`. It works in your real folders, so leave a repo alone while a run is using it.

## QA and demos

Pi's [qa agent](agents/pi/qa.md) uses [qa-evidence](qa-evidence/SKILL.md) and [agent-browser](https://github.com/vercel-labs/agent-browser) to verify changes in the running app, explore related regressions, and capture polished media on request. It reuses local verification skills. See [recording setup](qa-evidence/references/recording.md) for the Linux/WSL capture tools.

- **Pi:** `Use the qa subagent to verify this branch and check mobile and keyboard behavior.`
- **Claude Code:** `Use the Pi subagent to have Pi's qa agent record a captioned demo covering the MR's How to Test steps.`

From the project where you want QA, install the published skill:

```sh
npx skills add stephanieg467/skills --project --agent pi --skill qa-evidence --copy
```

The skills CLI installs the skill, not the Pi agent. With `pi-subagents` and `agent-browser` available, copy [qa.md](agents/pi/qa.md) from the published version to `.pi/agents/qa.md` for project-only use, then run `/reload`. If `qa` is already installed globally, you don't need a second copy. In Claude Code, use the [pi-subagent skill](pi-subagent/SKILL.md) and explicitly name Pi's `qa` agent. Other handoffs keep the no-delegation rule.

## Deprecated Skills

Skills I no longer use live in the [`deprecated`](deprecated) folder. They are kept for reference and are no longer maintained.

## Acknowledgments
* `second-opinion`: Based on my own sessions asking Claude and Pi to check each other's designs and plans.
* `qa-evidence`: Based on my own QA and recording sessions, using the [agent-browser](https://github.com/vercel-labs/agent-browser) core and exploratory testing guides by Vercel Labs.
* `create-verification-skill` and `maintain-verification-skill`: Adapted from the [pstack skills](https://github.com/cursor/plugins/tree/2776ddd2355d6d6c8747d3964600f28daf62f049/pstack/skills) by [Lauren Tan (poteto)](https://github.com/poteto), distributed under the MIT license retained in each skill directory.
* `drupal-knowledge`: Inspired by the structure and logic of the [`drupal-expert`](https://github.com/madsnorgaard/drupal-agent-resources/blob/main/.claude/skills/drupal-expert/SKILL.md) skill by [madsnorgaard](https://github.com/madsnorgaard).
* `code-review`: Adapted from the [`code-review`](https://github.com/mattpocock/skills) skill by [Matt Pocock](https://github.com/mattpocock), with the Technical axis, finding verification, and fix and comment modes taken from deprecated `cross-review`. The Security axis is inspired by the [`security-audit`](https://github.com/cloudflare/security-audit-skill) skill by [Cloudflare](https://github.com/cloudflare), reduced to a one-page brief. The comment mode guidance draws on [Good Code Reviews, Better Code Reviews](https://blog.pragmaticengineer.com/good-code-reviews-better-code-reviews/) by Gergely Orosz.
* `cross-review`: Inspired by the structure and logic of the [`code-review-and-quality`](https://github.com/addyosmani/agent-skills) skill by [Addy Osmani](https://github.com/addyosmani) and the [`code-review`](https://github.com/mattpocock/skills) skill by [Matt Pocock](https://github.com/mattpocock).
* `implement-plan`: Inspired by the structure and logic of the [`piv-implement`](https://github.com/coleam00/skills) skill by [Cole Medin](https://github.com/coleam00) and the [`incremental-implementation`](https://github.com/addyosmani/agent-skills) skill by [Addy Osmani](https://github.com/addyosmani).
* `research`: Adapted from the [`research`](https://github.com/mattpocock/skills) skill by [Matt Pocock](https://github.com/mattpocock), delegating to a `researcher` subagent modeled on the [`researcher`](https://github.com/nicobailon/pi-subagents/blob/main/agents/researcher.md) agent from [pi-subagents](https://github.com/nicobailon/pi-subagents).
* `understand-intent`: Inspired by the structure and logic of the [`grilling`](https://github.com/mattpocock/skills/tree/main/skills/productivity/grilling) skill by [Matt Pocock](https://github.com/mattpocock), reworked to confirm the user's intent with one short question at a time.
* `typescript-best-practices`: Inspired by the structure and logic of the [`typescript-best-practices`](https://github.com/cursor/plugins/blob/main/pstack/skills/typescript-best-practices/SKILL.md) skill by [Lauren Tan (poteto)](https://github.com/poteto) and the [`typescript-best-practices`](https://github.com/ofershap/typescript-best-practices) skill by [Ofer Shapira](https://github.com/ofershap).
* `drupal-update-modules` (`references/patch-auditing.md`): Inspired by the [`drupal-patch-reroll`](https://github.com/vijaycs85/drupal-contrib-skills/tree/main/skills/drupal-patch-reroll) skill by [vijaycs85](https://github.com/vijaycs85), with the reroll moved to a disposable clone and composer-patches v1/v2 behavior checked against the plugin source.
* `testing-standards` (`references/drupal.md`): Drupal mechanics adapted from a `drupal-automated-testing` skill based on guidance by phenaproxima ([Drupal core issue #3581672](https://www.drupal.org/project/drupal/issues/3581672)), with its test-level and data-provider advice replaced by cost-aware guidance.
* `drupal-knowledge` (Workflow step 1 and `references/contrib-research.md`): The version and API-contract checks and the installed-modules-first search order are taken from the [`drupal-solution-api-reference`](https://github.com/vijaycs85/drupal-contrib-skills/tree/main/skills/drupal-solution-api-reference) skill by [vijaycs85](https://github.com/vijaycs85).
* `drupal-knowledge` (`references/accessibility.md`): Drupal-specific mechanics selected from the `drupal-accessibility` skills in [AI Best Practices for Drupal](https://www.drupal.org/project/ai_best_practices) (`drupal/ai_best_practices`), with incorrect APIs removed and every claim checked against core source.
* `drupal-skills-audit`: Inspired by the [`drupal-skills-updater`](https://github.com/vijaycs85/drupal-contrib-skills/tree/main/skills/drupal-skills-updater) skill by [vijaycs85](https://github.com/vijaycs85), narrowed to a read-only audit of the installed Drupal skills against core change records, linter releases, and the project's core source.
* `jira` (`references/twg-commands.md`): Inspired by the `twg-jira` skill that Atlassian ships with the [Teamwork Graph CLI](https://github.com/atlassian/twg-cli), mainly its advice on field metadata, transition fields, and rich-text values.
