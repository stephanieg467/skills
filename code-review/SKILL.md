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

Two kinds of sub-agent do the work:

- **The four review axes** run as named Pi agents through Pi's `subagent` tool, in every round. Step 5 has the routing.
- **The comment verifier, comment poster, and fix worker** run through the `claude-agent-sdk` skill (`claude_agent_spawn` with `model` and `reasoning_effort`). If that skill is not available, use the native sub-agent tool with the same model and effort.

## Process

### 1. Parse arguments

Usage: `/code-review [fixed-point] [spec-paths...] [fix|comment] [model=<provider/model-id>[:<effort>]] [worker-model=<model>[:<effort>]] [poster-model=<model>[:<effort>]]`, in any order.

- The exact token `fix` turns on fix mode (step 8). The exact token `comment` turns on comment mode (step 7). Without either, fix is the default.
- The model tokens each apply to different agents. The part after a colon is the effort; if a token has no effort, use `high`.

  | Token | Applies to | Value | Without the token |
  | --- | --- | --- | --- |
  | `model=` | the four review axes | Pi `provider/model-id` | each named agent's configured model and reasoning |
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

Sub-agents may not be able to run Git, so they review the diff file and read the untracked files directly, not a command.

### 3. Identify the spec source

Look for the originating spec, in this order, and stop at the first hit:

1. The spec paths from the arguments.
2. If jira skill exists. A Jira key (`ABC-123`) in the branch name or commit messages, fetched with the `jira` skill: summary, description, and acceptance criteria.
3. The current branch's PR/MR description: `gh pr view --json title,body` on GitHub, `glab mr view` on GitLab.
4. If nothing is found, ask the user where the spec is. If they say there isn't one, skip the **Spec** sub-agent and report "no spec available".

### 4. Identify the standards sources

- Every repo file that documents how code should be written. `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, and `CODING_STANDARDS.md` must be on the list when they exist.
- Every available skill whose description matches the diff's file types or kind of change. For example: `typescript-best-practices` for `.ts`/`.tsx`, `testing-standards` for tests and fixtures, `code-comments` for new or changed functions, and a framework skill (React, MUI, Drupal, and so on) for the code it covers. Pass their `SKILL.md` paths.

If a skill conflicts with a repo file, the repo file wins.

### 5. Spawn the four sub-agents in parallel

| Axis | Pi agent |
| --- | --- |
| Standards | `code-reviewer` |
| Spec | `spec-reviewer` |
| Technical | `code-reviewer`, as a separate invocation |
| Security | `code-reviewer`, as a separate invocation |

If only `subagents_enable` is visible, call it first; `subagent` works from the next request. Then launch every axis in one call, leaving out Spec when there is no spec:

```typescript
subagent({
  workflow: "parallel",
  args: { tasks: [
    { agent: "code-reviewer", label: "Standards review", cwd: "<absolute repo path>", task: "<prompt>" },
    { agent: "spec-reviewer", label: "Spec review", cwd: "<absolute repo path>", task: "<prompt>" },
    { agent: "code-reviewer", label: "Technical review", cwd: "<absolute repo path>", task: "<prompt>" },
    { agent: "code-reviewer", label: "Security review", cwd: "<absolute repo path>", task: "<prompt>" },
  ] },
  options: { context: "fresh" },
})
```

- If the user passed `model=`, add `model: "<provider/model-id>:<effort>"` to every task. Otherwise omit `model`, because any value replaces the agent's configured model and reasoning.
- The run is in the background, and its completion wakes you. Wait for every result before step 6.
- If the `subagent` tool or a named agent is unavailable, or an axis fails to launch or finish, report the exact error as a blocker and stop. Do not switch to another agent or model, `claude-agent-sdk`, or a `pi` shell command, and do not review the axis yourself.

Each prompt contains:

- "Read and follow `<skill-dir>/references/<axis>-brief.md`. Review only the <axis> axis; other agents cover the rest. You are read-only: do not edit files. The brief and the finding format below replace the review duties, checklist, and output format in your agent instructions. Return only findings in that format, or `No findings`, plus any checks you could not run. Leave out strengths, recommendations, and compliance or merge verdicts. Do not ask the supervisor for a decision; report blockers in your result."
- The review target: the diff file path, the commit list, and the relevant untracked files, which are part of the target and must be read in full.
- The **Finding format** section below, pasted in full.
- For **Standards** ([references/standards-brief.md](references/standards-brief.md)): the standards-source paths from step 4.
- For **Spec** ([references/spec-brief.md](references/spec-brief.md)): the spec paths from step 3, including the file holding any fetched contents.
- For **Technical** ([references/technical-brief.md](references/technical-brief.md)) and **Security** ([references/security-brief.md](references/security-brief.md)): nothing extra.

Write fetched spec contents and other long material to files in the scratch dir and pass their absolute paths. The call's `args` are limited to 16 KiB in total.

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
- **escalate**: needs a product, API, scope, or architecture decision from the user.

Do not reject a Standards finding because the plan, report, or ticket asked for that code. Only an exception the plan records as user-approved does that; otherwise accept the finding and note that the plan caused it.

Reject a Security finding only when you can cite the control or fact that stops it. If you cannot check one of its steps, escalate it and name that step.

Merge duplicates within an axis and keep the sub-agent's severity unless verification changes it. Keep the accepted and escalated findings as a numbered list; later rounds update it instead of rediscovering them.

Write every report and comment in plain, everyday language with short sentences.

Present the accepted findings under `## Standards`, `## Spec`, `## Technical`, and `## Security` headings, ordered by severity. Do **not** merge or rerank findings across axes. Follow with rejected findings (one-line reason each) and escalated ones.

End with:

- total accepted findings per axis, and the worst issue _within each axis_;
- **Ready to merge?** Yes | With fixes | No, with one sentence of reasoning.

### 7. Comment mode

Make no code changes, and replace step 6's report with the one in step 5 below. Asking for comment mode is the go-ahead to post, so run these steps without asking, except where one says to ask.

1. **Verify independently.** Spawn one fresh, read-only sub-agent on the worker model. Its prompt contains the review target (as in step 5), your accepted findings, and the accept, reject, escalate, Standards, and Security rules from step 6. It checks each finding against the code on its own and returns accept, reject, or escalate with a one-line reason. The agreed findings are the ones you both accept. Post only those.
2. **Check the target.** Find the PR/MR for the current branch. If none exists, draft the comments as in the next step, output them for the user to paste with the `path:line` above each finding comment, and stop. If the review covered uncommitted changes, or the local `HEAD` differs from the PR/MR head commit, ask before posting: the comments would point at code reviewers cannot see. Then read the existing comments, and set aside every agreed finding that repeats a point already raised, even in a resolved thread, because a second comment would be a duplicate. If you set findings aside and none remain, skip to the report.
   - GitHub: `gh api --paginate repos/{owner}/{repo}/pulls/<number>/comments` for inline comments, and `gh pr view <number> --comments` for the rest. Neither one shows both.
   - GitLab: `glab mr note list <iid>`.
3. **Draft** the comments in the format below.
   - Write one comment per agreed finding. When findings from different axes share a cause and a location, write one comment for them. When the same issue appears in several places, write one comment on the first and list the other locations in it.
   - Order them Critical, Required, Consider, Nit. Drop Nits when there are more than three.
   - Record each finding comment's path and line next to its body, not in it, because the platform already shows them above an inline comment.
   - End with one summary comment: whether the change is ready to merge, which comments must be fixed first, and which are optional. Name each comment in a few words instead of repeating it. Include the findings set aside as already raised, because they still affect whether the change is ready. If an escalated finding is the only thing that could block the merge, leave the verdict out and tell the user why in the report.
4. **Post.** Spawn one fresh sub-agent on the poster model with the drafted comments, the path and line for each finding comment, the PR/MR number, and the platform. Its prompt starts: "Read and follow `<skill-dir>/references/posting-brief.md`." ([references/posting-brief.md](references/posting-brief.md))
5. **Report** to the user: the link to each posted comment, any post that failed, and the findings not posted (rejected by the verifier, already raised, dropped Nits, or escalated) with one-line reasons. For each escalated finding, also draft a question the user could post to the author. Do not post it, because the user may be able to answer it themselves.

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
- Say what is wrong, why it matters, and the smallest fix.
- Cite only sources the PR/MR's readers can open: repo files, the ticket or spec, and public docs. Your skills are private to you, so never name a skill or point to "our standards" (for example `testing-standards` or `code-comments`). Give the concrete problem and its consequence instead. If a finding has no reason beyond a skill's rule, leave it out and list it in the report.
- If the fix is an exact small replacement, add a `suggestion` block (GitHub: ```` ```suggestion ````, GitLab: ```` ```suggestion:-0+0 ````).

### 8. Fix mode

After the report, send the accepted Critical and Required findings to one worker sub-agent, on the worker model, to fix. Leave the fixes uncommitted.

- If any finding is escalated, ask the user to decide it and wait for the answer before launching the worker. Never send a finding to the worker while it needs a decision the user has not made. If the worker reports that a fix needs one, stop and ask the same way.
- Accepted findings that need no such decision are fixed without asking.
- The worker runs focused checks and the affected runtime journeys through the project's `verify-<app>` skill, retaining evidence after cleanup.
- If runtime verification is needed but no relevant skill exists, ask before creating one with `create-verification-skill`. Declined or unavailable setup is blocked verification.
- For fixes without runtime behavior, record verification as not applicable with a reason.

Then run a follow-up round. Refresh the snapshot with `review-scope.sh <base-sha> <scratch-dir>/review-<n>.diff`, and rerun only the affected axes, launched as in step 5 with the same agents, fresh context, and any `model=` override. Their prompt carries the same items as step 5, the findings just fixed, and the other open findings from the list, with this instruction in place of the brief's full review: "Check only (1) whether each fixed finding is resolved, (2) whether the fix introduced a concrete defect in the code it touches, and (3) whether each listed open finding still stands. Do not re-review the rest of the change, and do not report new Consider or Nit items. Return one line per listed finding saying whether it is resolved or still stands, then any new finding in the finding format." Verify their findings as in step 6 and update the list.

Stop after three review rounds, or earlier when no Critical or Required finding remains. Do not spend a round on Consider or Nit items; list them for the user instead.

Before declaring completion, verify the final state yourself:

1. Refresh the snapshot with the base SHA, then inspect the final diff and the relevant untracked files.
2. Rerun the focused checks. If you cannot run one, say that its result is reported by the worker only.

Report the rounds, the findings fixed, the findings still open (including escalated and declined ones), the checks run with outcomes and who ran them, and runtime verification results with evidence paths. Report failed or blocked verification explicitly rather than assigning smoke checks to the user.

#### Update the PR/MR description

If you fixed anything and the branch has an open PR/MR, keeping its description accurate is part of fix mode. Do it yourself, without asking and without telling the user to run a skill.

The description covers only pushed commits, so update it right after the fixes are pushed. That applies both when the user asks you to push them and when the user says they already have. Until then, end the report with: "The fixes are uncommitted. Tell me to commit and push them, and I'll update the PR/MR description too."

Pass `pr-mr-description` these arguments: `<platform> <id> origin/<target-branch> <what the fixes changed and why>`. Take the reasons from the findings, because the diff does not show them.

- **In Claude Code:** invoke the `pr-mr-description` skill. It starts its own Haiku sub-agent, so do not wrap it in another one.
- **In Pi**, where the `claude_agent_spawn` tool is available: call it with `model: "haiku"`, `reasoning_effort: "high"`, and `working_dir` set to the absolute repo path. Then wait for the result with `claude_agent_wait`. Use this prompt:

  ```text
  Read and follow <absolute path of pr-mr-description's SKILL.md> yourself, with these arguments: <arguments>
  Change only the PR/MR description. Do not edit files in the repo, commit, push, or change the title, target, or state.
  Report what you changed, or that the description was already accurate, plus anything you could not confirm.
  ```

Tell the user what changed in the description. If the skill is missing or the sub-agent fails, report the exact error instead of writing the description yourself.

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
