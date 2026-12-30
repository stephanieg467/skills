---
name: code-review
description: Use when the user wants to review a branch, PR/MR, work-in-progress changes, changes since a commit or tag, or the result of implement-plan.
argument-hint: "[fixed-point] [spec-paths...] [fix|comment] [model=<provider/model-id>[:<effort>]] [worker-model=<model>[:<effort>]] [poster-model=<model>[:<effort>]]"
---

Four-axis review of the changes since a fixed point, including uncommitted work:

- **Standards**: does the code conform to this repo's documented coding standards?
- **Spec**: does the code faithfully implement the plan, ticket, or PR/MR it came from?
- **Technical**: is the code correct, performant, and simple?
- **Security**: does the change let someone do or see something they should not?

Each axis runs as a **parallel sub-agent** so they don't pollute each other's context, then this skill verifies and aggregates their findings. Start every sub-agent with a fresh context window.

The skill runs in Pi and in Claude Code. If the `claude_agent_spawn` tool is available, you are in Pi; read [references/agents-in-pi.md](references/agents-in-pi.md). Otherwise you are in Claude Code; read [references/agents-in-claude-code.md](references/agents-in-claude-code.md). That file says how to start every agent below.

The skill also runs unattended. Never ask the user anything or wait for an answer, even where another skill you load says to ask. If something cannot be done, finish the rest and report it.

**Action safety:** Do not delete existing data, run other destructive operations, or do anything that needs credentials you do not already have or changes credentials, such as rotating a key. You may clean up test data created by a check. Use already available credentials for normal Git, platform, and documented verification commands. Skip the blocked action, finish the rest of the fix, and list the smallest action needed under **Needs you**. Keep its finding open, but exclude the skipped action from later fix rounds.

## Process

### 1. Parse arguments

Usage: `/code-review [fixed-point] [spec-paths...] [fix|comment] [model=<provider/model-id>[:<effort>]] [worker-model=<model>[:<effort>]] [poster-model=<model>[:<effort>]]`, in any order.

- The exact token `fix` turns on fix mode (step 8). The exact token `comment` turns on comment mode (step 7). Without either, fix is the default.
- The model tokens each apply to different agents. The part after a colon is the effort; if a token has no effort, use `high`.

  | Token | Applies to | Value | Without the token |
  | --- | --- | --- | --- |
  | `model=` | the four review axes | Pi `provider/model-id` | the default in the file for your tool |
  | `worker-model=` | the comment verifier (step 7) and fix worker (step 8) | Claude model | `opus:high` |
  | `poster-model=` | the comment poster (step 7) | Claude model | `haiku:high` |

  For example, `model=openai-codex/gpt-6.2-sol:medium worker-model=sonnet poster-model=haiku:medium`.
- Every token that is an existing file is a spec path, such as a plan or an implementation report.
- Any other token is the fixed point (a commit SHA, branch name, tag, `main`, `HEAD~5`, etc.).
- If there is no fixed point, use the default branch: `git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'`, falling back to `main`. Say which one you used.

### 2. Pin the review target

The review target is the current working tree compared with the merge-base of the fixed point and `HEAD`: committed, staged, and unstaged tracked changes as one net diff, plus the relevant untracked files.

Run `<skill-dir>/scripts/review-scope.sh <fixed-point> <scratch-dir>/review-1.diff` from the repo, with the diff path outside the repo. It fails on a fixed point that does not resolve to a commit; stop there and report it. Otherwise it writes the tracked diff and prints the base SHA, the commits since it, and the untracked files. Record the base SHA, because every later round passes it instead of the fixed point so the baseline and scope never move.

The relevant untracked files are the printed ones minus plan and report files. If the diff is empty and no relevant untracked file remains, stop and report that there is nothing to review. An untracked-only change is still reviewed.

In fix mode, also run `<skill-dir>/scripts/fix-commits.sh snapshot <scratch-dir>/baseline.txt` now. It records which files already had uncommitted changes and saves the starting HEAD alongside them, so the fixes can be committed and pushed without earlier work.

Sub-agents may not be able to run Git, so they review the diff file and read the untracked files directly, not a command.

### 3. Identify the spec source

Look for the originating spec, in this order, and stop at the first hit:

1. The spec paths from the arguments.
2. If jira skill exists. A Jira key (`ABC-123`) in the branch name or commit messages, fetched with the `jira` skill: summary, description, and acceptance criteria.
3. The current branch's PR/MR description: `gh pr view --json title,body` on GitHub, `glab mr view` on GitLab.

If nothing is found, skip the **Spec** axis and report "no spec available".

### 4. Identify the standards sources

- Every repo file that documents how code should be written. `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, and `CODING_STANDARDS.md` must be on the list when they exist.
- Every available skill whose description matches the diff's file types or kind of change. For example: `typescript-best-practices` for `.ts`/`.tsx`, `testing-standards` for tests and fixtures, `code-comments` for new or changed functions, and a framework skill (React, MUI, Drupal, and so on) for the code it covers. Pass their `SKILL.md` paths.

If a skill conflicts with a repo file, the repo file wins.

### 5. Spawn the four sub-agents in parallel

Launch every axis the way the file for your tool says, leaving out Spec when there is no spec. Wait for every result before step 6.

In every round, if an axis fails to launch or finish, retry it once, then continue with the others. A missing axis does not hold back the later steps, including the commit and push in fix mode. Never review an axis yourself. Name the missing axis and its exact error in the report. If no axis finished, even with a fallback your tool's file allows, report that as a blocker and stop. If a caller's instructions say to stop when an axis fails, follow them instead.

Each prompt contains:

- "Read and follow `<skill-dir>/references/<axis>-brief.md`. Review only the <axis> axis; other agents cover the rest. You are read-only: do not edit files. The brief and the finding format below replace the review duties, checklist, and output format in your agent instructions. Return only findings in that format, or `No findings`, plus any checks you could not run. Leave out strengths, recommendations, and compliance or merge verdicts. Do not ask the supervisor for a decision; report blockers in your result."
- The review target: the diff file path, the commit list, and the relevant untracked files, which are part of the target and must be read in full.
- The **Finding format** section below, pasted in full.
- For **Standards** ([references/standards-brief.md](references/standards-brief.md)): the standards-source paths from step 4.
- For **Spec** ([references/spec-brief.md](references/spec-brief.md)): the spec paths from step 3, including the file holding any fetched contents.
- For **Technical** ([references/technical-brief.md](references/technical-brief.md)) and **Security** ([references/security-brief.md](references/security-brief.md)): nothing extra.

Write fetched spec contents and other long material to files in the scratch dir and pass their absolute paths.

#### Finding format

Report only findings caused or made reachable by the review target. Aim for under 400 words, but shorten findings before dropping any, and go over rather than drop a Critical or Required one:

- Each finding names a concrete, current issue, not a hypothetical one.
- Each finding is backed by source evidence, a test or reproduction, or a contradiction with a cited contract (standard, spec line, API, or schema).
- A standards or spec finding qualifies when the changed code breaks the rule or misses the requirement.
- Do not report pre-existing problems in nearby code that the change does not cause or make reachable.
- Never copy a secret value into a finding. Give its type and location instead, because findings can end up in a PR/MR comment.

Write each finding as:

```text
[Severity] path/to/file.ext:line
Issue: <what is wrong>
Why: <concrete failure, risk, or rule broken>
Evidence: <quoted hunk, test result, spec line, or cited standard>
Fix: <smallest safe fix>
```

Severity is one of:

- **Critical**: bug, exploitable security hole, data loss, or broken functionality. Blocks merge.
- **Required**: real defect or clear standards violation. Must be fixed before merge.
- **Consider**: worth doing, not required.
- **Nit**: minor and optional.

### 6. Verify and report

Do not forward sub-agent output mechanically. Check each finding against the review target and the surrounding code, then mark it:

- **accept**: real, and worth acting on in this change.
- **reject**: wrong, speculative, not caused by the review target, or pure taste. Note why in one line.
- **escalate**: needs a product, API, scope, or architecture decision. Report it with the decision it needs, and leave it undecided here; steps 7 and 8 settle it.

Do not reject a Standards finding because the plan, report, or ticket asked for that code. Only an exception the plan records as user-approved does that; otherwise accept the finding and note that the plan caused it.

Reject a Security finding only when you can cite the control or fact that stops it. If you cannot check one of its steps, escalate it and name that step.

Merge duplicates within an axis and keep the sub-agent's severity unless verification changes it. Keep the accepted and escalated findings as a numbered list; later rounds update it instead of rediscovering them.

Write every report and comment in plain, everyday language with short sentences.

Present the accepted findings under `## Standards`, `## Spec`, `## Technical`, and `## Security` headings, ordered by severity. Do **not** merge or rerank findings across axes. Follow with rejected findings (one-line reason each) and escalated ones.

End with:

- total accepted findings per axis, and the worst issue _within each axis_;
- **Ready to merge?** Yes | With fixes | No, with one sentence of reasoning. Do not answer Yes while an axis is missing because it failed.

### 7. Comment mode

Make no code changes, and replace step 6's report with the one in step 6 below. Asking for comment mode is the go-ahead to post.

1. **Verify independently.** Spawn one fresh, read-only sub-agent on the worker model. Its prompt contains the review target (as in step 5), your accepted and escalated findings, and the accept, reject, escalate, Standards, and Security rules from step 6. It checks each finding against the code on its own and returns accept, reject, or escalate with a one-line reason. If it fails, retry it once; if it fails again, post nothing and put the drafts in the report instead.
2. **Settle the decisions.** If you or the verifier escalated a finding and neither of you rejected it, settle it as [references/settling-decisions.md](references/settling-decisions.md) says. The agreed findings are the ones you both accept, plus the ones settled as worth raising. Post only those.
3. **Check the target.** Find the PR/MR for the current branch. If none exists, draft the comments as in step 4, then skip to the report in step 6 without posting. Include the drafts for the user to paste, with the `path:line` above each finding comment.

   If the review covered uncommitted changes, or the local `HEAD` differs from the PR/MR head commit, reviewers cannot see all the code you reviewed. Fetch the head commit, then check each agreed finding against its version of the file (`git show <head-sha>:<path>`). Keep only the findings that are also true there, and take their line numbers from that version. List the rest in the report.

   Then read the existing comments, and set aside every agreed finding that repeats a point already raised, even in a resolved thread, because a second comment would be a duplicate. If you set findings aside and none remain, skip to the report.
   - GitHub: `gh api --paginate repos/{owner}/{repo}/pulls/<number>/comments` for inline comments, and `gh pr view <number> --comments` for the rest. Neither one shows both.
   - GitLab: `glab mr note list <iid>`.
4. **Draft** the comments in the format below.
   - Write one comment per agreed finding. When findings from different axes share a cause and a location, write one comment for them. When the same issue appears in several places, write one comment on the first and list the other locations in it.
   - Order them Critical, Required, Consider, Nit. Drop Nits when there are more than three.
   - Record each finding comment's path and line next to its body, not in it, because the platform already shows them above an inline comment.
   - End with one summary comment: whether the change is ready to merge, which comments must be fixed first, and which are optional. Name each comment in a few words instead of repeating it. Include the findings set aside as already raised, because they still affect whether the change is ready. Mention only code that is in the PR/MR.
   - If no posted or already raised finding blocks the merge, but an open decision could, an axis is missing, or the local code differs from the PR/MR, leave the verdict out and say why in the report.
5. **Post.** Spawn one fresh sub-agent on the poster model with the drafted comments, the path and line for each finding comment, the PR/MR number, and the platform. Its prompt starts: "Read and follow `<skill-dir>/references/posting-brief.md`." ([references/posting-brief.md](references/posting-brief.md))
6. **Report** to the user: the link to each posted comment, any post that failed, and the findings not posted (rejected by the verifier, already raised, only in local code, dropped Nits, or still open) with one-line reasons, any missing axis, and the two lists from **Report the decisions**. For each finding still open because of a decision, also draft a question the user could post to the author. Do not post it, because the user may be able to answer it themselves.

These examples show a Required finding, a Consider finding that appears in two places, and a summary:

````markdown
Required: `applyDiscount()` reads `$cart->total` before `recalculate()` runs, so a coupon added in the same request applies to the stale total. Moving the call below `recalculate()` on line 91 fixes it, and a test adding a coupon and an item in one request would catch a regression.
````

````markdown
Consider: `buildInvoiceTotals()` repeats the tax loop from `buildTotals()`, so a change to tax rounding has to be made twice and the two totals can drift apart. It could call `buildTotals()` instead. The same loop is in `src/Report/Export.php:52`.
````

````markdown
Not ready to merge yet. The stale discount total needs fixing first, because customers would be charged the wrong amount. The repeated tax loop is optional and could be a follow-up.
````

- Start each finding comment with its severity.
- Write each comment to the code, not the author.
- Word a comment that rests on a settled decision as a suggestion with its reason, because the author may choose differently.
- Say what is wrong, why it matters, and the smallest fix.
- Cite only sources the PR/MR's readers can open: repo files, the ticket or spec, and public docs. Your skills are private to you, so never name a skill or point to "our standards" (for example `testing-standards` or `code-comments`). Give the concrete problem and its consequence instead. If a finding has no reason beyond a skill's rule, leave it out and list it in the report.
- If the fix is an exact small replacement, add a `suggestion` block (GitHub: ```` ```suggestion ````, GitLab: ```` ```suggestion:-0+0 ````).

### 8. Fix mode

Each round goes:

1. If a finding was escalated, or the last worker reported a fix that needs a decision, settle them all together as [references/settling-decisions.md](references/settling-decisions.md) says.
2. Send the accepted Critical and Required findings, with any settled decision they depend on, to one fresh worker sub-agent on the worker model. Never send it a finding that still needs a decision. If there is nothing to fix, skip to the final checks.
3. Run the follow-up review below.

Include **Action safety** above verbatim in the worker's prompt. The prompt also says:

- Fix only these findings, and do not stage, commit, or push.
- You cannot ask anyone and must not start sub-agents. If a fix turns out to need a product, API, scope, or architecture decision, leave it out and report the decision it needs.
- Run focused checks and the affected runtime journeys through the project's `verify-<app>` skill, retaining evidence outside the repo after cleanup. If there is no such skill, do not create one; report runtime verification as blocked. For fixes without runtime behavior, report it as not applicable with a reason.
- Report the files changed for each finding, and each check with its result.

If the worker fails, do not retry it automatically, because it may have left partial edits. Check `git status`, keep only fixes you can confirm are complete, and list the other findings as open.

For the follow-up review, refresh the snapshot with `review-scope.sh <base-sha> <scratch-dir>/review-<n>.diff`, and rerun only the affected axes, launched as in step 5. Their prompt carries the same items as step 5, the findings just fixed, the settled decisions, and the other open findings from the list, with this instruction in place of the brief's full review: "Check only (1) whether each fixed finding is resolved, (2) whether the fix introduced a concrete defect in the code it touches, and (3) whether each listed open finding still stands. Do not re-review the rest of the change, and do not report new Consider or Nit items. Return one line per listed finding saying whether it is resolved or still stands, then any new finding in the finding format." Verify their findings as in step 6 and update the list.

Stop after three review rounds, or earlier when no actionable Critical or Required finding or decision remains. After the third, leave what remains unfixed and list it as open. Do not spend a round on Consider or Nit items; list them for the user instead.

Before declaring completion, verify the final state yourself:

1. Refresh the snapshot with the base SHA, then inspect the final diff and the relevant untracked files.
2. Rerun the focused checks. If you cannot run one, say that its result is reported by the worker only.

Then commit and push. Your own Git commands could sweep in the user's changes, so use the script:

1. Leave a fix uncommitted if it broke a check, or if any file it changed is listed in `baseline.txt`. Do the same for every fix that shares a file with it or depends on it. Say so in the report.
2. Commit the other fixes with `<skill-dir>/scripts/fix-commits.sh commit <scratch-dir>/baseline.txt <message-file> <path>...`. Give each settled decision its own commit when its files allow it, so it can be undone alone. Match the style of `git log --oneline -10`.
3. Run `<skill-dir>/scripts/fix-commits.sh push <scratch-dir>/baseline.txt`. If it refuses or the push fails or times out, leave the commits local and report why. If the branch was never pushed or already had unpublished commits, list publishing it under **Needs you**. Never force-push or work around a refusal.
4. If the push succeeded and the branch has an open PR/MR, update its description through the `pr-mr-description` skill, started the way the file for your tool says. Pass it these arguments: `<platform> <id> origin/<target-branch> <what the fixes changed and why>`. Take the reasons from the findings and settled decisions, because the diff does not show them. If the skill is missing or fails, report the exact error instead of writing the description yourself. Never open or merge a PR/MR.

End with one report that stands on its own, because the user may see only the last message:

- the rounds, the findings fixed, and the findings still open;
- any missing axis, and the updated **Ready to merge?** answer;
- the checks run, with outcomes and who ran them;
- runtime verification results with evidence paths, reporting failed or blocked verification explicitly rather than assigning smoke checks to the user;
- the commits, whether they were pushed, and what changed in the PR/MR description;
- the two lists below.

### Report the decisions

Both modes end their report with these lists, leaving out an empty one. Put the decisions that `second-opinion` would normally have asked the user about first, and mark them **Normally yours**. If a decision's commit also holds bug fixes, a revert would bring the bugs back, so name the lines to change instead.

```markdown
**Decided for you**
1. **Normally yours:** <choice>, because <reason>. Agents: <agreed | disagreed, so the smallest undoable option | one agent's opinion>. Undo: <exact step, such as `git revert <sha>`>.
2. <choice>, because <reason>. Agents: <…>. Undo: <…>.

**Needs you**
1. <skipped item>: <smallest action needed>.
```

## Why separate axes

A change can pass one axis and fail another:

- Code that follows every standard but implements the wrong thing → **Standards pass, Spec fail.**
- Code that does exactly what the plan asked but breaks the project's conventions → **Spec pass, Standards fail.**
- Code that matches the spec and the standards but mishandles an empty list → **Technical fail.**
- Code that passes all three but lets one customer open another's invoice → **Security fail.**

Reporting them separately stops one axis from masking another.

## Gotchas

- No `git diff` includes untracked files. List them in every prompt, or new files go unreviewed.
- A bare `git diff` shows only unstaged changes, and `git diff <ref>...HEAD` shows only commits, so either one silently drops staged fixes. Take every snapshot with `review-scope.sh`.
- The plan and report describe intent and claims. They are not proof; the Spec brief tells the sub-agent to verify them, so do not soften that.
- A false positive posted on a PR/MR costs trust. That is why comment mode adds an independent verifier on top of step 6.
