# Master plan mode

A master plan splits one repo's work into ordered parts. Each part gets its own implementer, review loop, and MR, and each MR is stacked on the one before it.

## Master plan format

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

## Check before the first part

Read the master and every child in full, and do steps 1.1, 1.2, and 1.4 for all of them. Resolve every plan path to an absolute path. Stop and ask, without starting any part, if:

- the master has its own `## Tasks`, or its list is empty, is not numbered, or repeats a child;
- a child is unreadable, has no `## Tasks` or `## Validation`, or has its own `## Child Plans`;
- a child depends on a later part;
- the plans change more than one repo;
- a tracked file has uncommitted changes (`git status --porcelain --untracked-files=no` prints anything), because they would leak into a part's branch and review;
- two children share a slug, or a part's branch or report already exists. For existing work, ask whether to resume and from which part. Never reset or overwrite it yourself.

Each part's branch is `feature/<child-slug>`. Strip `.plan.md` or `.md` from the child's file name to get the slug. Check for duplicate slugs before starting.

## Run each part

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

## When a part stops

Stop the whole run when a gate fails after the last round, the implementer reports a blocker, the Opus or Pi run cannot use the named model and effort, or a push or MR fails. Never substitute another model or effort. Do not push the stopped part or open its MR if its gate did not pass, and do not start later parts. Leave its commits and every earlier MR in place, then report. Continue only if the user resolves the problem or explicitly waives it, and list each waiver under Deviations. A part waived with Critical or Required findings open gets a draft MR.

## Report

Use the step 6 structure once for the whole run. Give each part its own block in place of the repo block, headed ``**Part <n>: <title>** on `<branch>` ``, with its start and final SHA. Group the review rounds and checks by part. Set the status to `stopped at part <n>: <reason>` if the run stopped, and list the parts not started. Then list each of the master's acceptance criteria with the part that met it, or mark it as not met. Work this out from the part reports and reviews; do not run a review of the whole stack.
