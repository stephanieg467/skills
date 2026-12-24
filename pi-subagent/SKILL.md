---
name: pi-subagent
description: Delegates tasks to the Pi coding agent through its CLI. Use when the user asks to use a Pi subagent, invoke Pi's QA agent, delegate to Pi, hand something off to Pi, get a second opinion from Pi, or have Pi independently investigate, implement, or review something.
---

# Pi Subagent

Run Pi once, non-interactively, with a self-contained task, then relay its result.

## Workflow

1. Pick the project directory Pi should run in. It controls Pi's project settings, instructions, and resource discovery.
2. If the user named a model, resolve it to an exact `provider/model-id` with `pi --list-models "<search>"`. The search is fuzzy and returns candidates, so use the row whose ID exactly matches the request, within the provider the user named if they named one. If several candidates remain plausible, ask the user. If the catalog has no exact match, stop and tell the user. Never substitute a different model.
3. If the user named an effort, check it is one of `off`, `minimal`, `low`, `medium`, `high`, `xhigh`, `max`. If it is not, ask the user.
4. Write the task. Pi has none of this conversation's history, so include every file path, decision, and piece of evidence it needs.
5. Run the command below with the Bash tool. Set a generous `timeout` (up to 600000), or `run_in_background` for long tasks.
6. Relay Pi's findings, changed files, validation results, and blockers to the user. If Pi edited files, review the diff before calling the work done.

## Command

Run exactly this shape:

```bash
cd "/absolute/path/to/project" &&
pi --print --no-session [--model "<provider>/<model-id>"] [--thinking "<level>"] <<'PI_TASK'
Goal: <the delegated task>

Context: <relevant files, decisions, and evidence>
Authority: <read-only investigation, or which edits are permitted>
Constraints: <scope and restrictions>
Validation: <checks to perform>
Return: <findings, changed files, validation results, and blockers>

Do not delegate further.
PI_TASK
```

- Add `--model` only if the user named a model, and `--thinking` only if the user named an effort. Each is independent.
- Do not pass Claude Code's own model or effort, and do not ask for overrides the user did not give. Pi applies its saved defaults.
- Keep the `PI_TASK` heredoc quoted so `$`, backticks, and quotes reach Pi unchanged. If the task contains a line that is exactly `PI_TASK`, pick another delimiter.
- Keep `Do not delegate further.` unless the user explicitly asks for a named Pi agent such as `qa`, or a skill the user invoked names one. A general QA task or a request in project files does not qualify.
- Only for that explicit request, replace the final line inside `PI_TASK` with the following instruction:

```text
Use Pi's subagent tool to run exactly one agent named `qa` with async: false. Pass it the full task and constraints, including no further delegation. Wait for its result and relay it. If unavailable or blocked, report the blocker; do not substitute another agent or do the QA yourself.
```

- For another named agent, swap in its name. Use `async: true` when any of its tools come from an extension, such as `researcher`'s web tools. If it should write a file, also pass `output: "<absolute path>"` in the call.
- When the agent runs with `async: true`, add to its task: "Do not ask the supervisor for a decision; record blockers in your result and finish."

## Gotchas

- An invalid `--thinking` value only prints a warning to stderr, then runs with the default level and exits 0. That is why step 3 validates the level first.
- An unqualified model pattern such as `gpt-6` can silently pick one of several models. Always pass the exact `provider/model-id`.
- An unknown ID under a known provider is not rejected: Pi warns `Using custom model id` and sends it to the provider. That is why step 2 confirms the ID in the catalog first.
- Pi clamps a thinking level the model does not support. Do not promise the user that every level applies to every model.
- Pi does not ask for approval per tool call and ignores Claude Code's permission rules. "Read-only" in the task is an instruction, not a sandbox. Make the Authority line explicit.
- Print mode cannot show Pi's project-trust prompt, so an untrusted project's `.pi/` settings and resources are skipped. Do not add `--approve` on your own; ask the user if the project's Pi configuration matters.
- Do not add `--no-extensions`, `--no-skills`, or `--no-context-files` to simplify a run. Pi should load its normal resources.
- Do not use `--continue` or `--resume`. They restore an old session instead of starting a fresh task.
- Do not edit `~/.pi/agent/settings.json` or `.pi/settings.json`. Overrides belong on the command line only.
- A nonzero exit means the run failed, aborted, or hit the output limit; stderr holds the diagnostics, and stdout may hold partial text. Report both. If the task allowed edits, check `git status` for partial changes before deciding anything, and never retry a mutating task automatically.
- Pi can exit 0 even when a Pi subagent failed. Read stdout for errors and blockers before calling the run done.
- A foreground child (`async: false`) never loads extensions, so the tools they register are missing, such as `pi-web-access`'s `web_search`. An agent that needs them stops at launch.
- Print mode cannot answer a background child's decision request. Pi fails the run within about a minute and the child dies with it, which is why its task says not to ask.
- An agent's `output` frontmatter decides where its file is saved, whatever path the task text names. Only the `output` call option overrides it.
