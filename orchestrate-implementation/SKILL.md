---
name: orchestrate-implementation
description: Orchestrates implementation, independent review, fixes and PRs or MRs for a brief or plan across one or more repos. For a single-repo master plan, runs the cycle once per child plan in order and stacks the PRs or MRs.
argument-hint: "<brief-path | inline task> | --plan <plan-path | master-plan-path>  [--rounds N] [--target <branch>] [--no-push]"
disable-model-invocation: true
---

# Orchestrate Implementation

You orchestrate, and you own git and the MRs. Opus subagents write the code, Pi reviews it, and Haiku subagents write the MR descriptions. You do not edit project files yourself.

## Inputs

- **Brief mode (default):** a path to a brief file. If the user gives an inline task instead, write it to a scratch brief outside the repo, so that the subagents and Pi work from the same spec.
- **Plan mode:** `--plan <plan-path>` points to a plan written by `plan-implementation`. Use this mode only when the flag is given. Never infer it from the file's contents.
- **Master plan mode:** `--plan` points to a file with a `## Child Plans` heading, outside any code block. Read [Master plan mode](#master-plan-mode) before step 1; it changes how the steps below run. Every other `--plan` file is an ordinary plan.
- `--rounds N` sets the maximum number of review rounds. The default is 3.
- `--target <branch>` sets the MR target branch in every repo. Without it, each MR targets its repo's default branch.
- `--no-push` makes the run commit but not push. It also skips step 5.

## 1. Prepare

1. Read the brief or plan in full. Look for contradictions, for example a Goal that says "don't run tests" while a Step asks for them. Pick the reading the document states most plainly, and record the choice for the subagents' briefs and the final report. Ask the user only if the conflict changes what gets built.
2. List the repos the brief or plan changes. If it does not make clear which repos are involved, ask. Most runs have one repo; every step below that names a repo runs once per repo.
3. In each repo, record the start SHA with `git rev-parse HEAD`. Then record `git status --short`; the files it lists are not yours to stage or commit.
4. In each repo, find the default branch with `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'`, falling back to `main`. Find the platform from `git remote get-url origin`: a `github.com` remote is GitHub, and any other host is GitLab.
5. In brief mode, if a repo's current branch is its default branch, stop and ask which branch to use. Every repo uses the same branch name. In plan mode, `implement-plan` creates the branch itself.

## 2. Implement

Spawn one Agent per repo with `subagent_type: "general-purpose"` and `model: "opus"`, running in the background. Start them together; they work independently of each other. Fill in this brief:

```markdown
Repo: <path>   Branch: <branch>
<Multi-repo>  Change only this repo. Other agents handle <other repo paths>.
<Brief mode>  Spec: <brief-path>. Make only the changes it describes for this repo. Ignore its process steps (review, commit, push).
<Plan mode>   Plan: <plan-path>. Invoke the `implement-plan` skill on it and follow it, with these exceptions:
              run every task inline, and stop after writing the report instead of handing off to code-review.
<Plan mode, multi-repo>  Run only the tasks that change this repo, and write the report as <plan-dir>/<plan-slug>.<repo-name>.report.md.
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

When the reports arrive, compare each one with the spec yourself. Treat every departure as a deviation, even one the subagent did not label as such. In a multi-repo run, also read each repo's diff since its start SHA and confirm the repos agree where they meet (a field, an endpoint, a payload shape) as the spec defines it; a mismatch is a deviation. If a deviation changes what gets built, ask the user before continuing. Otherwise, carry it into the final report with your judgment of whether it was justified.

## 3. Review loop

Repeat up to the round limit:

1. Run Pi through the `pi-subagent` skill, in the background, with the task below. One Pi run covers every repo.
2. Pi returns code-review's step 6 report for each repo. The issues to fix are its Critical and Required findings. Consider and Nit findings are not fixed; list them in the final report.
3. If no Critical or Required finding remains, stop the loop.
4. If any finding is escalated, ask the user to decide it before sending anything to a subagent.
5. Send each repo's issues to that repo's subagent with SendMessage, so it keeps its context. Do not spawn a new agent. In plan mode, it commits each fix as its own commit. In brief mode, it leaves the fixes uncommitted.

After the last round, do not fix what remains. List it in the report as open.

Pi task, filled into the `pi-subagent` command:

```text
Goal: Run the code-review skill once per repository below, on its changes since its start SHA, with these spec paths: <brief-path> | <plan-path> <report-path(s)>. Stop after step 6 (verify and report). Do not run fix mode or comment mode.
Repositories: <repo-path> since <start-sha>, one per line.
Context: <brief mode: "The changes are uncommitted." | plan mode: "The changes are committed per task, plus any uncommitted fixes."> <multi-repo: "The repositories implement one spec together. Read the others when a finding depends on how they meet.">
Authority: Read-only. Do not edit, stage, or commit files.
Return: The step 6 report for each repository, grouped by repository, with each finding's severity and axis. If a repository has none, say "No issues" for it.
Delegate only to the sub-agents the code-review skill calls for.
```

## 4. Commit and push

In each repo:

1. Run `git status --short` and compare it with the baseline from step 1.3. Your files are the ones that are new or changed since then.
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
5. **Otherwise create it** with a placeholder body, which the Haiku subagent replaces. Add `--draft` when step 5.3 says draft.
   - GitHub: `gh pr create --head <branch> --base <target> --title "<title>" --body "Description pending."`
   - GitLab: `glab mr create --source-branch <branch> --target-branch <target> --title "<title>" --description "Description pending." --yes`
6. **Write the descriptions.** Once every MR exists, spawn one fresh Agent per MR with `subagent_type: "general-purpose"`, `model: "haiku"`, and `effort: "high"`, in the foreground. Start them together. Fill in this brief:

   ```markdown
   Repo: <path>   Platform: <github|gitlab>   MR: <id> <url>   Target: <target-branch>
   Background, to read only: <brief-or-plan-path> <report-path(s)>. They are not in the repo, so never link, name, or paste them, or anything under prompts/.
   <Multi-repo> Sibling MRs, part of the same change: <url>, one per line. Mention and link each one in the description.

   Invoke the `pr-mr-description` skill with `<platform> <id> origin/<target-branch>` and apply the description to this MR.

   Rules:
   - Change only the description. Do not edit files, commit, push, or change the title, target, draft state, labels, assignees, or reviewers.
   - If anything is unclear, or the MR does not match the details above (for example, its target branch), stop and report back instead of guessing.

   Report back:
   - The applied description in full. This overrides pr-mr-description's rule against printing it.
   - The CLI output confirming the update.
   - Anything you flagged, such as a mismatch or a claim the diff does not support.
   ```

7. **Check each MR yourself.** Do not trust the subagent's summary. Read it back with `gh pr view <id> --json url,baseRefName,isDraft,body` or `glab mr view <id> -F json`. Confirm that the target is the one from step 5.2, that the description replaced the placeholder, that it does not link or quote the brief, plan, report, or `prompts/`, and, in a multi-repo run, that it links the sibling MRs. Record every failed check for the report; do not edit the MR yourself.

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
- <what the Haiku subagents flagged, failed read-back checks, a reused MR's unexpected target, a fallback title>

## Checks
- Ran: <command> — <result> — <subagent | orchestrator>
- Not verified: <tests not run, visual or runtime behavior, anything Pi's review could not prove>
```

## Master plan mode

A master plan splits one repo's work into ordered parts. Each part gets its own implementer, review loop, and MR, and each MR is stacked on the one before it.

### Master plan format

The master holds the shared context, decisions, and acceptance criteria. `## Child Plans` is a numbered list with one link per part, in execution order. Paths are relative to the master's directory.

```markdown
# Order export

## Intent and Scope
<shared context>

## Acceptance Criteria
<criteria for the whole feature>

## Inherited Decisions
<decisions every part must follow>

## Child Plans

1. [Export data model](parts/export-data-model.md)
2. [Export job](parts/export-job.md)
3. [Export screen](parts/export-screen.md)
```

Each child is a complete plan in the `plan-implementation` format, with its own tasks, validation, and blockers. Task numbers may continue across children, for example 1–6, 7–11, and 12–13. A task may depend on an earlier part, for example "Depends on: task 8 in `export-job.md`".

### Check before the first part

Read the master and every child in full, and do steps 1.1, 1.2, and 1.4 for all of them. Resolve every plan path to an absolute path. Stop and ask, without starting any part, if:

- the master has its own `## Tasks`, or its list is empty, is not numbered, or repeats a child;
- a child is unreadable, has no `## Tasks` or `## Validation`, or has its own `## Child Plans`;
- a child depends on a later part;
- the plans change more than one repo;
- a tracked file has uncommitted changes (`git status --porcelain --untracked-files=no` prints anything), because they would leak into a part's branch and review;
- two children share a slug, or a part's branch or report already exists. For existing work, ask whether to resume and from which part. Never reset or overwrite it yourself.

Each part's branch is `feature/<child-slug>`. Strip `.plan.md` or `.md` from the child's file name to get the slug. Check for duplicate slugs before starting.

### Run each part

Finish steps 1–5 for one part before starting the next, and never run two parts at once. A part is the unit of work: do not split it into a cycle per task. Follow the plan-mode instructions, with these changes.

**Step 1, prepare.** Check prerequisites when they apply. Stop before a blocked step, not before the whole part if only final verification needs user input. Create the branch yourself:

- First part: run `git fetch origin <target>`, then `git switch --no-track -c <branch> origin/<target>`. The target is `--target` if given, else the default branch.
- Every later part: run `git switch -c <branch> <previous-final-sha>`. Do not wait for the previous MR to merge.

Then record the start SHA and the `git status --short` baseline from step 1.3. The start SHA stays fixed for the whole part. Confirm the master and child are still readable; if they are tracked files the new branch lacks, stop and ask.

**Step 2, implement.** Spawn a new Agent for each part with `model: "opus"` and `effort: "high"`. Fill in the step 2 brief with the child as the plan and tests allowed. Replace the restriction on `git status` and `git diff` with:

```markdown
Master plan: <master-path>. Read it first for shared context, decisions, and acceptance criteria. Implement only <child-path>; other parts are separate work.
Branch: I already created it. Stay on it. Check the worktree as implement-plan requires. These baseline files are not yours to change or commit: <list>.
Report: <child-dir>/<child-slug>.report.md. Leave it uncommitted.
```

**Step 3, review.** Before each round, stop if the wrong branch is checked out. Have the implementer commit any remaining changes belonging to this part, apart from the report. Record `HEAD` as the reviewed SHA.

- Every round is a new Pi run through `pi-subagent` with `--model "openai-codex/gpt-6.1-sol" --thinking "high"`. Confirm the exact model ID first, as that skill describes.
- In the Pi task, use the part's start SHA and these spec paths: `<master-path> <child-path> <report-path>`. Add to its Context: "Review only this part. The child plan sets its scope. Work the master assigns to other parts is not missing work. Ignore these untracked files, which predate the part: <list>."
- `--rounds` applies to each part separately.
- When you send fixes to the part's implementer, also ask it to rerun the **Validate** command of every affected task and the child's `## Validation` checks, then update the report. Read the results before the next round.

**Gate.** Continue to step 4 only when all of these are true:

- The implementation report says COMPLETE, and every required check passed on the current code.
- The last Pi run finished all three axes, with no Critical or Required finding and no undecided escalation.
- The part's branch is still checked out at the reviewed SHA, with no uncommitted code changes. This is the part's final SHA.

**Step 5, open the MR.**

- Title: the child's first heading, prefixed with `<KEY>: ` if the child or master names a ticket. Do not fetch the Jira title, because the parts would share it.
- Target: the first part uses the target from its step 1. Every later part targets the previous part's branch, so its MR shows only its own changes. If an existing MR targets another branch, stop and ask before changing its description.
- In the Haiku brief, give the child and its report as the background, not the master. For later parts, add: "Stacked on <previous MR url>. Link it and say this MR should merge after it. Describe only this part's changes." In step 5.7, confirm that link is there.

With `--no-push`, still create every branch from the previous final SHA, so the stack exists locally.

### When a part stops

Stop the whole run when a gate fails after the last round, the implementer reports a blocker, the Opus or Pi run cannot use the named model and effort, or a push or MR fails. Never substitute another model or effort. Do not push the stopped part or open its MR if its gate did not pass, and do not start later parts. Leave its commits and every earlier MR in place, then report. Continue only if the user resolves the problem or explicitly waives it, and list each waiver under Deviations. A part waived with Critical or Required findings open gets a draft MR.

### Report

Use the step 6 structure once for the whole run. Give each part its own block in place of the repo block, headed ``**Part <n>: <title>** on `<branch>` ``, with its start and final SHA. Group the review rounds and checks by part. Set the status to `stopped at part <n>: <reason>` if the run stopped, and list the parts not started. Then list each of the master's acceptance criteria with the part that met it, or mark it as not met. Work this out from the part reports and reviews; do not run a review of the whole stack.

## Gotchas

- Pi's "No issues" means the diff reads correctly. It is not proof that the change works: Pi runs no tests and never sees the UI. Always fill in "Not verified".
- In a past run, the brief said "if no woff2 converter is installed, stop and ask", and the subagent found one in `node_modules` and used it without saying so. Subagents resolve "stop and ask" conditions themselves, so check each one in the spec against the report.
- `pi-subagent` normally ends the task with `Do not delegate further.` This task replaces that line, because code-review spawns its three axis sub-agents. Without them, the review degrades to a single pass.
- Each Pi run starts a fresh session, so code-review's follow-up rounds do not apply. Every round is a full review of everything since the start SHA. That is why the start SHA is recorded before the subagents run.
- The brief tells each subagent to run `implement-plan` inline. In delegated mode, the context would sit with throwaway workers, and the fixes you send with SendMessage would reach an agent that never saw the code.
- When the user later asks for "just these tests", run the project's own test script with the spec path (for example `pnpm test <spec>`). Do not call the runner directly; the script carries the project's config.
- `pr-mr-description` asks the user before creating an MR when none exists, which stalls a foreground subagent. That is why step 5 creates every MR before the Haiku subagents start.
- In C2R-1818, a hand-made MR targeted the epic branch `C2R-1809` instead of `main`. Haiku caught it only because its brief named the expected target. Always pass the target, and read it back in step 5.7.
