---
name: orchestrate-work
description: Takes tickets, descriptions, and colleagues' MRs across several projects and works through them unattended, up to open MRs and posted reviews. Ends with a short summary and the decisions to check.
argument-hint: "<text | path to a Markdown file>"
disable-model-invocation: true
---

# Orchestrate Work

Take the work in `$ARGUMENTS` to open MRs and posted reviews without the user. If it is a path, read the file.

You only coordinate: start subagents, check their results, and report. Never edit project files, plan, or review yourself. The user is away, so do not ask anything or wait for a reply. "MR" also means a GitHub PR.

## 1. Start the run

1. Create `orchestrator-runs/<YYYY-MM-DD>-<name>/` in the folder that holds the repos, outside every repo, with one subfolder per task.
2. Keep a progress log in its `run.md`: each task's repo, step, branch, commits, MR link, and blockers. Update it after every step. After an interruption, check the real branch, MR, and comments before repeating a step.
3. Find the absolute paths of [references/unattended-brief.md](references/unattended-brief.md) and of these skills: `decide-architecture`, `plan-implementation`, `orchestrate-implementation`, `code-review`. Look at `../<skill-name>/SKILL.md` relative to this skill's directory, or else in your other skill folders. Some cannot be invoked as skills, so subagents read the files.

## Subagents

Run every step below as a fresh `Agent` call with `subagent_type: "general-purpose"`, the model named in the step, `effort: "high"`, and `run_in_background: true`. End your turn while they run; each one wakes you when it finishes. They pass files, not conversation, so fill in this prompt:

```text
Read and follow <absolute path of unattended-brief.md> first. It overrides any skill that would stop and wait for the user.
Task: <the step, with the absolute path of the SKILL.md it follows>
Inputs: <absolute file paths, including setup.md once it exists>
From the user: <their own words about this task>
Write to: <exact absolute path of each output>
Return: a short summary, the decisions made, and any blockers.
```

After each step, read its output file. If a subagent fails or its file is missing, check the real state of the repo and the MR, then start that step once more. If it fails again, mark the task as blocked. A failed task does not stop the others.

## 2. Read and order the tasks

1. **Code tasks:** start one Haiku subagent per task, all together, read-only in the repos.
   - It saves the full ticket with its comments to `ticket.md`, or the user's text if there is no ticket. For Jira it uses `acli jira workitem view <KEY> --fields '*all' --json`.
   - It reports which repo the task belongs to, with evidence from the ticket and the code. A ticket key does not identify a repo, because several repos share a key prefix. If the evidence does not settle it, it names the best match and says so.
   - It reports the intended base branch, and what it found about the task's size.
2. **Colleague reviews:** match the MR to a folder by its `origin` remote.
3. **Size:** a code task is small if it changes one repo, adds no new module or contract, and is cheap to undo.
4. **Order:** run different repos in parallel, but only one task at a time per repo. Reviews count as tasks, and a task that changes two repos uses both. A task that depends on another waits for it. If they share a repo, the later one uses the earlier one's job branch as its base and target.
5. Tell the user in one line per task which repo you chose, its size, and what runs in parallel. Then continue.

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
4. Create the job branch from the intended base with `git fetch origin <base>` and `git switch --no-track -c <branch> origin/<base>`. Name it the way the repo names its branches, and include the ticket key. The base is also the MR's target. To continue an existing branch, switch to it instead.
5. Record the job branch, the target, the starting commit, and the absolute paths of the repo's `AGENTS.md`, `CLAUDE.md`, and project skills.

## 4. Run a colleague review

1. **Set up** with one Haiku subagent. It does set-up steps 1 and 3, and records the paths from step 5. It saves the MR's number, link, target branch, title, and description to `mr.md`, and the MR's ticket, if it has one, to `ticket.md`. Then it runs `git fetch origin <target>`, `git fetch origin refs/merge-requests/<number>/head` (on GitHub `refs/pull/<number>/head`), and `git switch --detach FETCH_HEAD`. A detached checkout is always the latest version, leaves the user's own copy of the branch alone, and cannot be pushed by accident.
2. **Review** with one Opus subagent. It follows `code-review` with the arguments `origin/<target> <ticket.md> <mr.md> comment`, and writes the skill's report to `review.md`. Leave out `<ticket.md>` if there is none. Give it the MR number, because there is no current branch to look the MR up by. Always pass `comment`; without it the skill edits the colleague's code.
3. As soon as it finishes, message the user with the link to each posted comment. Do not hold it for the summary.

## 5. Give the repo back

After every task whose set-up switched branches, whether it worked or not, do this yourself before the next task in that repo:

- If there are no uncommitted changes and no untracked files beyond those in `setup.md`, switch back to the original branch, or to the original commit with `git switch --detach`.
- Otherwise leave the repo as it is, report what is there, and mark the remaining tasks in that repo as blocked.

## 6. Summary

When every task has finished or is blocked, send this and leave out empty parts:

```markdown
## Needs your eyes
1. <decision or serious problem>: <the choice>, because <reason>. To change it: <what that involves>.

## Projects
**<repo>**: <task>, <MR or review link> (ready | draft | reviewed | blocked)
- Changed: <one or two lines>
- Not verified: <checks not run or blocked, and any test changes left in the local site's database>

## How it ran
- <skills used, and review rounds>
- <every other decision, one line each>
```

**Needs your eyes** starts with parts of a ticket that were left out, then decisions the skills would normally have asked the user, then problems found along the way. Call them agent decisions, never the user's approval.

If the user overrules a decision, propose a change to the decision guide in the unattended brief. Do not edit it until they agree.
