---
name: orchestrate-work
description: Takes tickets, descriptions, and colleagues' MRs across several projects and works through them unattended, up to open MRs and posted reviews. Ends with a short summary and the decisions to check.
argument-hint: "<text | path to a Markdown file | run folder to resume>"
disable-model-invocation: true
---

# Orchestrate Work

Take the work in `$ARGUMENTS` to open MRs and posted reviews without the user. If it is a path, read the file.

You only coordinate: start subagents, check their results, and report. Never edit project files, plan, or review yourself. The user is away, so do not ask anything or wait for a reply. "MR" also means a GitHub PR.

## 1. Start the run

1. Create `orchestrator-runs/<YYYY-MM-DD>-<name>/` in the folder that holds the repos, outside every repo, with one subfolder per task.
2. Keep a progress log in its `run.md`: the user's request in their words but without secrets, and each task's repo, step, branch, target, commits, MR link, and blockers. Update it after every step.
3. Find the absolute paths of [references/unattended-brief.md](references/unattended-brief.md) and of these skills: `decide-architecture`, `plan-implementation`, `orchestrate-implementation`, `code-review`. Look at `../<skill-name>/SKILL.md` relative to this skill's directory, or else in your other skill folders. Some cannot be invoked as skills, so subagents read the files.
4. Read the brief's **Never** section; it binds you too. If the user's request explicitly allows something on that list, record it in `run.md` in their words, with the tasks it covers. Pass it to every subagent it affects, on the prompt's **Allowed** line.

**Pause** when the user asks: stop running subagents and Pi runs, log unfinished work, and give the repos back (section 5).

**Resume** when the user asks or passes a run folder: read its `run.md` instead of step 1. Check the real branch, MR, and comments before repeating a step. When an unfinished code task with a job branch has its turn, repeat set-up steps 1 and 3, then switch to that branch. If its target has new commits or was merged, move the job branch to the target, or what it was merged into, as in **Stack on an overlapping MR**. If the job branch has commits, leave it and only change the target, in `setup.md` and in its MR if this run opened one. Finish draft documents instead of starting over.

## Subagents

Run every step below as a fresh `Agent` call with `subagent_type: "general-purpose"`, the model named in the step, and `effort: "high"`. Run them in the foreground or background as your session's instructions say. If those say nothing, use `run_in_background: true` and end your turn while they run. Start all steps that are ready in one message, because foreground agents only run in parallel that way.

Subagents pass files, not conversation, so fill in this prompt:

```text
Read and follow <absolute path of unattended-brief.md> first. It overrides any skill that would stop and wait for the user.
Task: <the step, with the absolute path of the SKILL.md it follows>
Inputs: <absolute paths of the ticket, epic, attachments, setup.md, and earlier steps' documents, as far as they exist>
From the user: <their own words about this task>
Allowed: <the exceptions in run.md that affect this step, word for word, or "none">
Write to: <exact absolute path of each output>
Return: a short summary, the decisions made, and any blockers.
```

After each step, read its output file. Before a build, check the plan's decisions, and the second-opinion findings it did not apply, against the user's standards and the repo's rules:

- If one breaks the user's own standards, repeat the plan step with that conflict.
- If one contradicts only a repo rule, have a fresh Haiku subagent report what the code does, with file and line, because code is the source of truth. Then have a fresh Opus subagent choose the simplest solution and update the plan with it and the reason.

If a subagent fails or its file is missing, check the real state of the repo and the MR, then start that step once more. If it fails again, mark the task as blocked. A blocked task does not stop the ones after it.

## 2. Read and order the tasks

1. **Code tasks:** start one Haiku subagent per task, all together, read-only in the repos. It collects facts only: it does not judge the size, or suggest files or fields to change.
   - It saves the full ticket with its comments to `ticket.md`, or the user's text if there is no ticket. For Jira it uses `acli jira workitem view <KEY> --fields '*all' --json`.
   - It saves the parent epic, if there is one, to `epic.md` the same way.
   - It saves every attachment of both to `attachments/`. It lists them with `acli jira workitem attachment list --key <KEY> --json` and downloads each with `twg jira workitem attachment download --attachment-id <id> --output-path <file>`, because `acli` cannot download. It reports any that failed.
   - It reports which repo the task belongs to, with evidence from the ticket and the code. A ticket key does not identify a repo, because several repos share a key prefix. If the evidence does not settle it, it names the best match and says so.
   - It reports the repo's default branch, and the branches from `git ls-remote --heads origin` that carry the epic's key.
2. **Base branch:** use the base the user named. Otherwise use the parent epic's own branch on origin, such as `origin/ABC-100` for epic ABC-100. Otherwise use the default branch.
3. **Size:** judge it yourself from the ticket, epic, and attachments. A code task is small if it changes one repo, adds no new module or contract, and is cheap to undo. If that is unclear, it is not small.
4. **Colleague reviews:** match the MR to a folder by its `origin` remote.
5. **Order:** take the tasks in the user's order. If they gave none, run a task before the ones that depend on it.
   - Run different repos in parallel, unless a task depends on one in another repo. Reviews count as tasks, and a task that changes two repos uses both.
   - In a shared repo, finish one task completely before starting set-up or any later step of the next: its MR is open or it is blocked, and you gave the repo back. The next task is then planned against real code.
6. Tell the user in one line per task which repo and base you chose, its size, and what runs in parallel. Then continue.

## 3. Run a code task

| Step | Model | Task | Writes |
| --- | --- | --- | --- |
| Set up | Haiku | The set-up steps below | `setup.md` |
| Architecture, not for small tasks | Opus | Follow `decide-architecture` on `ticket.md` and stop after the document. If the work turns out to be small, write only that in the document. | `architecture.md` |
| Plan | Opus | Follow `plan-implementation` on `ticket.md` and `architecture.md`, if there is one | `plan.md` |
| Build | Opus | Follow `orchestrate-implementation` with `--plan <plan.md> --target <target>` | `report.md` |

If a task's repos have different targets, leave out `--target` and name each repo's target in the prompt.

**Set-up steps,** in each repo the task changes. Do steps 1–3 in all of them before changing any:

1. If a tracked file has uncommitted changes, or a conflict, merge, or rebase is unfinished, change nothing and report it. The task is then blocked.
2. If a branch with its own commits or an open MR already exists for this work, change nothing and report it. The task is then blocked, unless this run created it or the user asked to continue it.
3. Record the repo's absolute path, its current branch (or commit, if detached), and its untracked files from `git ls-files --others --exclude-standard`.
4. Create the job branch from the base with `git fetch origin <base>` and `git switch --no-track -c <branch> origin/<base>`. Name it the way the repo names its branches, and include the ticket key. The base is also the MR's target. To continue an existing branch, switch to it instead.
5. Record the job branch, the target, the starting commit, and the absolute paths of the repo's `AGENTS.md`, `CLAUDE.md`, and project skills.
6. Under **Open MRs**, list every other open MR into the base, whoever opened it, and every open MR into one of those MRs' branches, and so on up each stack. Find them with `glab mr list --target-branch <branch> -P 100` or `gh pr list --base <branch>`. Record each MR's link, source, target, and changed files, from `git diff --name-only origin/<target>...origin/<source>` after fetching both.

### Stack on an overlapping MR

A task keeps its base unless it must change a file that an MR under **Open MRs** also changes, or cannot work without that MR's code. Check this from the ticket after set-up, and from the plan's **Files** before the build. The architecture and plan subagents also stop and report an overlap as soon as they see one, which does not count as a failure.

1. **Choose the MR.** If several in one stack overlap, take the highest, because it contains the others. If they are not in one stack, take the one that shares the most files.
2. **Move the job branch** with one Haiku subagent. It confirms that the branch has no commits since the starting commit and no uncommitted changes to tracked files. Then it runs `git fetch origin <source>` and `git switch --no-track -C <job branch> origin/<source>` with the MR's source branch. If the branch is not empty, it changes nothing in Git, and the MR becomes an expected conflict.
3. **Update `setup.md`** in the same subagent. After a move, it records the new starting commit, the MR's source branch as the target, and the MR as **Stacked on**, and removes that MR and those below it in the stack from **Open MRs**. It moves any other overlapping MR to **Expected conflicts**, so that no step stops for it again.
4. **Continue on the new base.** Start the step that stopped again. If a plan already exists, start the plan step again to update it. If that step reports that the architecture no longer fits the new base, run the architecture step again first.

## 4. Run a colleague review

1. **Set up** with one Haiku subagent. It does set-up steps 1 and 3, and records the paths from step 5. It saves the MR's number, link, source and target branches, title, and description to `mr.md`, and the MR's ticket, if it has one, to `ticket.md`. Then it runs `git fetch origin <target> <source>`, `git checkout <source>`, and `git pull --ff-only origin <source>`, and confirms that `HEAD` is the MR's latest commit. If it is not, for example because the local copy of the branch has other commits, do not reset it. Report it; the task is then blocked.
2. **Review** with one Opus subagent. It follows `code-review` with the arguments `origin/<target> <ticket.md> <mr.md> comment`, and writes the skill's report to `review.md`. Leave out `<ticket.md>` if there is none. Give it the MR number, so it cannot pick the wrong MR. Always pass `comment`; without it the skill edits the colleague's code.
3. As soon as it finishes, message the user with the link to each posted comment. Do not hold it for the summary.

## 5. Give the repo back

After every task whose set-up switched branches, whether it worked or not, do this yourself before the next task in that repo:

1. If a code task left uncommitted changes, or untracked files that are not in `setup.md`, commit them by path to the job branch as unfinished work, with `git commit --no-verify`. Do not push. They come from the run, because set-up started without uncommitted changes, and a hook could reject unfinished work.
2. Switch back to the original branch, or to the original commit with `git switch --detach`.
3. If either step fails, or a change might be the user's, leave the repo as it is, report what is there, and mark the remaining tasks in that repo as blocked.

## 6. Summary

When every task has finished or is blocked, send this and leave out empty parts:

```markdown
## Needs your eyes
1. <what to decide or do>: <the agents' choice>, because <reason>. To change it: <what that involves>.

## Merge order
1. <MR link> → `<target>`
2. <MR link> → `<target>`, stacked on <MR link>

## Tasks
**<task>**, <repo>: <MR or review link> → `<target>` (ready | draft | reviewed | blocked: <reason>)
- Changed: <one or two lines>
- Not verified: <checks not run or blocked>
- After merging: <steps for the user>
- Smaller decisions: <number and topics>
- [Report](<path>), [architecture](<path>), [plan](<path>)
```

- **Needs your eyes** holds only serious problems (like a possible data leak), ticket parts left out, deviations from repo rules, and anything that could affect whether or when the user merges. Most urgent first. Call choices agent decisions, never the user's approval.
- **Merge order** appears only if an MR is stacked or has an expected conflict. Include MRs from outside the run that others are stacked on, and name each expected conflict.
- **Smaller decisions** counts every other choice, including disputed ones and unfixed review findings. Confirm that the linked files explain each.

If the user overrules a decision, propose a change to the decision guide in the unattended brief. Do not edit it until they agree.
