---
name: orchestrate-implementation
description: Orchestrates implementation, independent review, fixes and PRs or MRs for a brief or plan across one or more repos. For a single-repo master plan, runs the cycle once per child plan in order and stacks the PRs or MRs.
argument-hint: "<brief-path | inline task> | --plan <plan-path | master-plan-path>  [--rounds N] [--target <branch>] [--no-push]"
disable-model-invocation: true
---

# Orchestrate Implementation

You orchestrate, and you own git and the MRs. Opus workers write the code and the fixes, GPT-6.1 Sol reviews it in Pi, and Haiku workers write the MR descriptions. You do not edit project files yourself.

If a required tool, skill, model, effort, or review axis is unavailable or fails, stop and report the blocker. Never substitute another model, do the worker's or reviewer's job yourself, or change saved settings.

## Workers

This skill runs in Pi and in Claude Code. If the `claude_agent_spawn` tool is available, you are in Pi; load the `claude-agent-sdk` skill. Otherwise you are in Claude Code. Later steps name only the role, and this table says how to run it:

| | Pi | Claude Code |
| --- | --- | --- |
| Opus worker | `claude_agent_spawn` with `model: "claude-opus-5-6"`, `reasoning_effort: "high"` | `Agent` with `subagent_type: "general-purpose"`, `model: "opus"`, `effort: "high"` |
| Haiku worker | `claude_agent_spawn` with `model: "haiku"`, `reasoning_effort: "high"` | `Agent` with `subagent_type: "general-purpose"`, `model: "haiku"`, `effort: "high"` |
| Repo folder | Set `working_dir` to the absolute repo path | Covered by the brief, because `Agent` has no such setting |
| Wait for workers | `claude_agent_wait` | Wait for each call's report. If a call returns only an agent ID, wait for its completion notification |
| Check the model | `claude_agent_check` shows it after the worker finishes | Read its transcript with the command below |
| Run the Pi review | Bash in the foreground, without a `timeout` | Bash with `run_in_background: true`, because foreground calls stop at 10 minutes by default. Wait for it to finish |

- Start independent workers together, at most four at once.
- Every worker starts fresh and sees none of this conversation, so its brief must be complete. Use absolute paths for repos, specs, reports, and skills.
- A worker cannot ask the user. It reports a blocker, and you ask.
- A returned agent ID is not a result. When a worker finishes, read its full report for errors and blockers, and check that it ran on the model family the table names.
- Do not review, switch branches, commit, or push while a worker that writes code is running. Stop an abandoned worker before you replace it.

In Claude Code, list the models a worker ran on with:

```bash
grep -oh '"model":"claude[^"]*"' ~/.claude/projects/*/*/subagents/agent-<id>.jsonl | sort -u
```

## Inputs

- **Brief mode (default):** a path to a brief file. If the user gives an inline task instead, write it to a scratch brief outside the repo, so that the workers and Pi work from the same spec.
- **Plan mode:** `--plan <plan-path>` points to a plan written by `plan-implementation`. Use this mode only when the flag is given. Never infer it from the file's contents.
- **Master plan mode:** `--plan` points to a file with a `## Child Plans` heading, outside any code block. Only for such a file, read [references/master-plan-mode.md](references/master-plan-mode.md) before step 1; it changes how the steps below run. Every other `--plan` file is an ordinary plan.
- `--rounds N` sets the maximum number of review rounds. The default is 3.
- `--target <branch>` sets the MR target branch in every repo. Without it, each MR targets its repo's default branch.
- `--no-push` makes the run commit but not push. It also skips step 5.

## 1. Prepare

1. Confirm the prerequisites before changing any repo: the worker tools above, the exact model ID `openai-codex/gpt-6.1-sol` in `pi --list-models "gpt-6.1-sol"`, and the SKILL.md files of `pi-subagent`, `code-review`, and `pr-mr-description`, plus `implement-plan` in plan mode. Look for each skill at `../<skill-name>/SKILL.md` relative to this skill's directory, or else in your other skill folders.
2. Read the brief or plan in full. Look for contradictions, for example a Goal that says "don't run tests" while a Step asks for them. Pick the reading the document states most plainly, and record the choice for the workers' briefs and the final report. Ask the user only if the conflict changes what gets built.
3. List the repos the brief or plan changes. If it does not make clear which repos are involved, ask. Most runs have one repo; every step below that names a repo runs once per repo.
4. In each repo, record the start SHA with `git rev-parse HEAD`. Then record `git status --short`; the files it lists are not yours to stage or commit.
5. In each repo, find the default branch with `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'`, falling back to `main`. Find the platform from `git remote get-url origin`: a `github.com` remote is GitHub, and any other host is GitLab.
6. In brief mode, if a repo's current branch is its default branch, stop and ask which branch to use. Every repo uses the same branch name. In plan mode, `implement-plan` creates the branch itself.

## 2. Implement

Start one Opus worker per repo, all together. Fill in this brief:

```markdown
Repo: <absolute-path>   Branch: <branch>
Work only in this folder: start every shell command with `cd "<absolute-path>" &&`, and use absolute file paths.
Repo instructions: <absolute paths of the AGENTS.md and CLAUDE.md files that apply>. Read and follow them first.
Skills: <absolute SKILL.md paths of the skills that match this work, plus implement-plan in plan mode>.
<Multi-repo>  Change only this repo. Other workers handle <other repo paths>.
<Brief mode>  Spec: <brief-path>. Make only the changes it describes for this repo. Ignore its process steps (review, commit, push).
<Plan mode>   Plan: <plan-path>. Read the `implement-plan` SKILL.md and follow it on this plan, with these exceptions:
              run every task inline, and stop after writing the report instead of handing off to code-review.
<Plan mode, multi-repo>  Run only the tasks that change this repo, and write the report as <plan-dir>/<plan-slug>.<repo-name>.report.md.
<If any>      Reading of contradictions: <the choice from step 1.2>

Rules:
- Before editing, read and follow the skills above and any other skill whose description matches the files and kind of change. If one is missing, or you are unsure whether it applies, stop and report back to me.
- Do all the work yourself. Do not start subagents or reviews. You cannot ask the user anything, so report every question to me as a blocker.
- <Brief mode> Do not stage, commit, stash, or push. I own git.
- <Plan mode> Commit as implement-plan says. Never push.
- Do not run `git status` or `git diff`, except the `git status` that `implement-plan` asks for. I check the worktree myself.
- If the spec says to stop and ask in some situation, stop and report back to me. Do not pick an alternative yourself.
- Use the project's own scripts (package.json, composer.json, Makefile, and so on) for lint, type checks, and tests. Do not assume a runner.
- Run lint and type checks on the files you touched. Run tests only if the spec allows it: <yes/no>.

Report back:
- Files changed.
- How each requirement was met.
- Every deviation from the spec, including any "stop and ask" condition you worked around.
- Each check you ran, with its result, and each check you skipped.
```

When the reports arrive, compare each one with the spec yourself. Treat every departure as a deviation, even one the worker did not label as such. In a multi-repo run, also read each repo's diff since its start SHA and confirm the repos agree where they meet (a field, an endpoint, a payload shape) as the spec defines it; a mismatch is a deviation. If a deviation changes what gets built, ask the user before continuing. Otherwise, carry it into the final report with your judgment of whether it was justified.

If a worker stops on a blocker, resolve it with the user, then start a fresh Opus worker with the same brief plus:

```markdown
Continuing earlier work: <what is done, the current SHA, and the user's decision>.
The commits since <start-sha>, the existing report, and the uncommitted changes outside this baseline belong to this work: <files from step 1.4>.
You are approved to resume at the first unfinished task and to update the report. Do not ask again.
```

## 3. Review loop

Repeat up to the round limit:

1. Start a fresh Pi run through the `pi-subagent` skill, with `--model "openai-codex/gpt-6.1-sol" --thinking "high"` and the task below. One Pi run covers every repo. Read its full output before continuing, because Pi can exit 0 even when a review axis failed.
2. Pi returns code-review's step 6 report for each repo. The issues to fix are its Critical and Required findings. Consider and Nit findings are not fixed; list them in the final report.
3. If no Critical or Required finding remains, stop the loop.
4. If any finding is escalated, ask the user to decide it before starting a fix worker.
5. Start a fresh Opus worker for each repo with issues, using the fix brief below. Read its check results before the next round.

After the last round, do not fix what remains. List it in the report as open.

Fix brief:

```markdown
Fix only the findings below. The original brief is context, not an instruction to start over.
Findings: <this repo's Critical and Required findings, in full>
Original brief: <the complete step 2 brief>
Earlier work: <the worker's report, with its deviations and check results>
Current state: branch <branch> at <current-sha>. The changes since <start-sha>, including uncommitted ones, belong to this work. These baseline files do not: <files from step 1.4>.
<Plan mode>   Commit each fix as its own commit. You are approved to update the existing report at <report-path>.
<Brief mode>  Leave the fixes uncommitted.
Run focused checks on what you changed, within the original brief's rules on tests.
Report back: how each finding was fixed, files changed, deviations, and each check with its result.
```

Pi task, filled into the `pi-subagent` command. Its last line replaces that command's `Do not delegate further.`:

```text
Goal: Read and follow <absolute path of code-review's SKILL.md> once per repository below, on its changes since its start SHA, with model=openai-codex/gpt-6.1-sol:high and these spec paths: <brief-path> | <plan-path> <report-path(s)>. Stop after step 6 (verify and report). Do not run fix mode or comment mode.
Repositories: <repo-path> since <start-sha>, one per line.
Context: <brief mode: "The changes are uncommitted." | plan mode: "The changes are committed per task, plus any uncommitted fixes."> <multi-repo: "The repositories implement one spec together. Read the others when a finding depends on how they meet.">
Authority: Read-only in the repositories. Do not edit, stage, or commit files there. You may write code-review's scratch files outside them.
Return: The step 6 report for each repository, grouped by repository, with each finding's severity and axis. If a repository has none, say "No issues" for it. List every check that was run, with its result.
Delegate only to code-review's four axes, and tell them not to delegate further. If an axis cannot run on that model or fails, report the exact error and stop. Do not substitute another model or review the axis yourself.
```

## 4. Commit and push

In each repo:

1. Run `git status --short` and compare it with the baseline from step 1.4. Your files are the ones that are new or changed since then.
2. Never stage `.claude/`, `prompts/`, plan files (`docs/plans/`, `docs/adr/`, `GLOSSARY.md`), the brief, or the implementation report, unless the repo's instructions allow it.
3. **Brief mode:** stage your files by path, never with `git add -A` or `git commit -a`. Match the style of `git log --oneline -10`, for example `ABC-123 - Add empty cart message`. Add the session's attribution trailer.
4. **Plan mode:** run `git diff --name-only <start-sha>..HEAD`. If it lists a file from step 2's never-stage list, stop and ask; do not rewrite history yourself. If uncommitted files from the work remain, ask before committing them.
5. Before pushing, confirm the branch is not the default branch. If it is, stop and ask.
6. Unless `--no-push` was given, run `git push origin <branch>`.

If the push fails with an authentication error, explain the fix for the repo's platform:

- **GitHub:** run `gh auth setup-git`.
- **GitLab:** set up glab as the credential helper for that host: `git config --global credential.https://<host>.helper '!glab auth git-credential'`, after `glab auth login --hostname <host>`.

## 5. Open the merge requests

Skip this step with `--no-push`, and for any repo whose push failed.

1. **Title:** `<KEY>: <Jira title>`, for example `C2R-1818: Metatag defaults per bundle and the absolute-canonical fix`. Take the key from the branch name, or else from the brief or plan. Fetch the title through the `jira` skill. If there is no key or the fetch fails, use the brief's or plan's first heading and note it in the report.
2. **Target:** `--target` if given, else the repo's default branch.
3. **State:** draft if the repo has Critical or Required findings open after the last round, otherwise ready.
4. **Find an existing MR** for the branch:
   - GitHub: `gh pr list --head <branch> --json number,url,baseRefName,isDraft`
   - GitLab: `glab mr list --source-branch <branch> -F json`

   If one exists, reuse it. Do not change its title, target, or state, because the user may have set them by hand. If its target differs from step 5.2, note it for the report.
5. **Otherwise create it** with a placeholder body, which the Haiku worker replaces. Add `--draft` when step 5.3 says draft.
   - GitHub: `gh pr create --head <branch> --base <target> --title "<title>" --body "Description pending."`
   - GitLab: `glab mr create --source-branch <branch> --target-branch <target> --title "<title>" --description "Description pending." --yes`
6. **Write the descriptions.** Once every MR exists, start one Haiku worker per MR, all together. Wait for every report before step 5.7. Fill in this brief:

   ```markdown
   Repo: <absolute-path>   Platform: <github|gitlab>   MR: <id> <url>   Target: <target-branch>
   Start every shell command with `cd "<absolute-path>" &&`.
   Background, to read only: <brief-or-plan-path> <report-path(s)>. They are not in the repo, so never link, name, or paste them, or anything under prompts/.
   <Multi-repo> Sibling MRs, part of the same change: <url>, one per line. Mention and link each one in the description.

   Read and follow <absolute path of pr-mr-description's SKILL.md> with the arguments `<platform> <id> origin/<target-branch>`, and apply the description to this MR.

   Rules:
   - Change only the description. Do not edit files, commit, push, or change the title, target, draft state, labels, assignees, or reviewers.
   - Do not start subagents. You cannot ask the user anything.
   - If anything is unclear, or the MR does not match the details above (for example, its target branch), stop and report back instead of guessing.

   Report back:
   - The applied description in full. This overrides pr-mr-description's rule against printing it.
   - The CLI output confirming the update.
   - Anything you flagged, such as a mismatch or a claim the diff does not support.
   ```

7. **Check each MR yourself.** Do not trust the worker's summary. Read it back with `gh pr view <id> --json url,baseRefName,isDraft,body` or `glab mr view <id> -F json`. Confirm that the target is the one from step 5.2, that the description replaced the placeholder, that it does not link or quote the brief, plan, report, or `prompts/`, and, in a multi-repo run, that it links the sibling MRs. Record every failed check for the report; do not edit the MR yourself.

## 6. Report

Use this structure:

```markdown
**Status:** pushed | committed (no push) | stopped: <reason>

**<repo>** on `<branch>`, one block per repo:
- Commits: <sha> <message>, one per line
- MR: <link> → `<target>`, draft | ready   (or "not opened: <reason>")

## Changes
<What changed, in 2–4 sentences, and the files.>

## Deviations
- <deviation> — justified | needs your call — <why>
- <how a contradiction in the spec was read, if there was one>

## Review rounds
- Round <n>: <Critical/Required count> → <fixed | open>; <Consider/Nit count> not fixed

## Open issues
- <findings left after the last round, and escalated ones>

## MR notes
- <what the Haiku workers flagged, failed read-back checks, a reused MR's unexpected target, a fallback title>

## Checks
- Ran: <command> — <result> — <worker | reviewer | orchestrator>
- Not verified: <tests not run, visual or runtime behavior, anything Pi's review could not prove>
```

## Gotchas

- Pi's "No issues" means the diff reads correctly. It is not proof that the change works. Report only the checks that were actually run, and always fill in "Not verified".
- In a past run, the brief said "if no woff2 converter is installed, stop and ask", and the worker found one in `node_modules` and used it without saying so. Workers resolve "stop and ask" conditions themselves, so check each one in the spec against the report.
- The Pi task must allow code-review's four axes, or the review degrades to a single pass. It must also pass `model=`, because `--model` sets only the coordinator and the axes would keep their own defaults.
- Each Pi run starts a fresh session, so code-review's follow-up rounds do not apply. Every round is a full review of everything since the start SHA. That is why the start SHA is recorded before the workers run.
- The brief tells each worker to run `implement-plan` inline, because Pi's Claude workers cannot start subagents.
- Pi refuses to start a Claude worker in a folder the user has not trusted. Ask the user to trust it; do not grant trust yourself.
- When the user later asks for "just these tests", run the project's own test script with the spec path (for example `pnpm test <spec>`). Do not call the runner directly; the script carries the project's config.
- `pr-mr-description` stops and reports when no MR exists, unless creating one was approved. That is why step 5 creates every MR before the Haiku workers start.
- In C2R-1818, a hand-made MR targeted the epic branch `C2R-1809` instead of `main`. Haiku caught it only because its brief named the expected target. Always pass the target, and read it back in step 5.7.
