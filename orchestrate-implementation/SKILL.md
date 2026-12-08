---
name: orchestrate-implementation
description: Orchestrates a change end to end. An Opus subagent implements a brief, or runs implement-plan on a plan. Pi reviews the result with code-review, the same subagent fixes the issues, and the work is committed and pushed. Use when the user says "implement this brief, have Pi review it, then push", "orchestrate", or "run the implement/review/push loop". Not for small edits the user wants made directly.
argument-hint: "<brief-path | inline task> | --plan <plan-path>  [--rounds N] [--no-push]"
disable-model-invocation: true
---

# Orchestrate Implementation

You orchestrate and own git. An Opus subagent writes the code, and Pi reviews it. You do not edit project files yourself.

## Inputs

- **Brief mode (default):** a path to a brief file. If the user gives an inline task instead, write it to a scratch brief outside the repo, so that the subagent and Pi work from the same spec.
- **Plan mode:** `--plan <plan-path>` points to a plan written by `plan-implementation`. Use this mode only when the flag is given. Never infer it from the file's contents.
- `--rounds N` sets the maximum number of review rounds. The default is 3.
- `--no-push` makes the run commit but not push.

## 1. Prepare

1. Read the brief or plan in full. Look for contradictions, for example a Goal that says "don't run tests" while a Step asks for them. Pick the reading the document states most plainly, and record the choice for the subagent's brief and the final report. Ask the user only if the conflict changes what gets built.
2. Record the start SHA with `git rev-parse HEAD`. Then record `git status --short`; the files it lists are not yours to stage or commit.
3. Find the default branch with `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'`, falling back to `main`. In brief mode, if the current branch is the default branch, stop and ask which branch to use. In plan mode, `implement-plan` creates the branch itself.

## 2. Implement

Spawn one Agent with `subagent_type: "general-purpose"` and `model: "opus"`, running in the background. Fill in this brief:

```markdown
Repo: <path>   Branch: <branch>
<Brief mode>  Spec: <brief-path>. Make only the changes it describes. Ignore its process steps (review, commit, push).
<Plan mode>   Plan: <plan-path>. Invoke the `implement-plan` skill on it and follow it, with these exceptions:
              run every task inline, and stop after writing the report instead of handing off to code-review.
<If any>      Reading of contradictions: <the choice from step 1.1>

Rules:
- Before editing, invoke every skill whose description matches the files and kind of change. If you are unsure whether one applies, stop and ask me.
- <Brief mode> Do not stage, commit, stash, or push. I own git.
- <Plan mode> Commit as implement-plan says. Never push.
- Do not run `git status` or `git diff`. I check the worktree myself.
- If the spec says to stop and ask in some situation, stop and report back to me. Do not pick an alternative yourself.
- Use the project's own scripts (package.json, composer.json, Makefile, and so on) for lint, type checks, and tests. Do not assume a runner.
- Run lint and type checks on the files you touched. Run tests only if the spec allows it: <yes/no>.

Report back:
- Files changed.
- How each requirement was met.
- Every deviation from the spec, including any "stop and ask" condition you worked around.
- Each check you ran, with its result, and each check you skipped.
```

When the report arrives, compare it with the spec yourself. Treat every departure as a deviation, even one the subagent did not label as such. If a deviation changes what gets built, ask the user before continuing. Otherwise, carry it into the final report with your judgment of whether it was justified.

## 3. Review loop

Repeat up to the round limit:

1. Run Pi through the `pi-subagent` skill, in the background, with the task below.
2. Pi returns code-review's step 6 report. The issues to fix are its Critical and Required findings. Consider and Nit findings are not fixed; list them in the final report.
3. If no Critical or Required finding remains, stop the loop.
4. If any finding is escalated, ask the user to decide it before sending anything to the subagent.
5. Send the issues to the same subagent with SendMessage, so it keeps its context. Do not spawn a new agent. In plan mode, it commits each fix as its own commit. In brief mode, it leaves the fixes uncommitted.

After the last round, do not fix what remains. List it in the report as open.

Pi task, filled into the `pi-subagent` command:

```text
Goal: Run the code-review skill on this repository's changes since <start-sha>, with these spec paths: <brief-path> | <plan-path> <report-path>. Stop after step 6 (verify and report). Do not run fix mode or comment mode.
Context: <brief mode: "The changes are uncommitted." | plan mode: "The changes are committed per task, plus any uncommitted fixes.">
Authority: Read-only. Do not edit, stage, or commit files.
Return: The step 6 report, with each finding's severity and axis. If there are none, say "No issues".
Delegate only to the sub-agents the code-review skill calls for.
```

## 4. Commit and push

1. Run `git status --short` and compare it with the baseline from step 1.2. Your files are the ones that are new or changed since then.
2. Never stage `.claude/`, `prompts/`, plan files (`docs/plans/`, `docs/adr/`, `GLOSSARY.md`), the brief, or the implementation report, unless the repo's instructions allow it.
3. **Brief mode:** stage your files by path, never with `git add -A` or `git commit -a`. Match the style of `git log --oneline -10`, for example `ABC-123 - Add empty cart message`. Add the session's attribution trailer.
4. **Plan mode:** run `git diff --name-only <start-sha>..HEAD`. If it lists a file from step 2's never-stage list, stop and ask; do not rewrite history yourself. If uncommitted files from the work remain, ask before committing them.
5. Before pushing, confirm the branch is not the default branch. If it is, stop and ask.
6. Unless `--no-push` was given, run `git push origin <branch>`. Show the MR or PR link if the remote prints one.

If the push fails with an authentication error, find the platform from `git remote get-url origin` and explain the fix:

- **GitHub:** run `gh auth setup-git`.
- **GitLab:** set up glab as the credential helper for that host: `git config --global credential.https://<host>.helper '!glab auth git-credential'`, after `glab auth login --hostname <host>`.

## 5. Report

Use this structure:

```markdown
**Status:** pushed | committed (no push) | stopped: <reason>   **Branch:** <branch>
**Commits:** <sha> <message>, one per line   **Pushed to:** <remote/branch, MR/PR link>

## Changes
<What changed, in 2–4 sentences, and the files.>

## Deviations
- <deviation> — justified | needs your call — <why>
- <how a contradiction in the spec was read, if there was one>

## Review rounds
- Round <n>: <Critical/Required count> → <fixed | open>; <Consider/Nit count> not fixed

## Open issues
- <findings left after the last round, and escalated ones>

## Checks
- Ran: <command> — <result> — <subagent | orchestrator>
- Not verified: <tests not run, visual or runtime behavior, anything Pi's review could not prove>
```

## Gotchas

- Pi's "No issues" means the diff reads correctly. It is not proof that the change works: Pi runs no tests and never sees the UI. Always fill in "Not verified".
- In a past run, the brief said "if no woff2 converter is installed, stop and ask", and the subagent found one in `node_modules` and used it without saying so. Subagents resolve "stop and ask" conditions themselves, so check each one in the spec against the report.
- `pi-subagent` normally ends the task with `Do not delegate further.` This task replaces that line, because code-review spawns its three axis sub-agents. Without them, the review degrades to a single pass.
- Each Pi run starts a fresh session, so code-review's follow-up rounds do not apply. Every round is a full review of everything since the start SHA. That is why the start SHA is recorded before the subagent runs.
- The brief tells the subagent to run `implement-plan` inline. In delegated mode, the context would sit with throwaway workers, and the fixes you send with SendMessage would reach an agent that never saw the code.
- When the user later asks for "just these tests", run the project's own test script with the spec path (for example `pnpm test <spec>`). Do not call the runner directly; the script carries the project's config.
