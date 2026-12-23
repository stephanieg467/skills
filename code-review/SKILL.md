---
name: code-review
description: "Reviews the changes since a fixed point (commit, branch, tag, or merge-base) along three axes in parallel sub-agents: Standards (repo docs and matching coding-standard skills), Spec (the plan, report, Jira ticket, or PR/MR description it implements), and Technical (correctness, security, performance, simplicity). Verifies every finding before reporting, and can fix accepted findings or post them as PR/MR comments. Use when the user wants to review a branch, a PR or MR, work-in-progress changes, or the result of implement-plan, or asks to \"review since X\"."
argument-hint: "[fixed-point] [spec-paths...] [fix|comment] [model=<model>[:<effort>]] [poster-model=<model>[:<effort>]]"
---

Three-axis review of the changes since a fixed point, including uncommitted work:

- **Standards**: does the code conform to this repo's documented coding standards?
- **Spec**: does the code faithfully implement the plan, ticket, or PR/MR it came from?
- **Technical**: is the code correct, secure, performant, and simple?

Each axis runs as a **parallel sub-agent** so they don't pollute each other's context, then this skill verifies and aggregates their findings. Start every sub-agent with a fresh context window.

Spawn every sub-agent through the `claude-agent-sdk` skill (`claude_agent_spawn` with `model` and `reasoning_effort`), because this skill usually runs in Pi. If that skill is not available, as inside Claude Code, use the native sub-agent tool with the same model and effort. The comment poster (step 7) uses the poster model; every other sub-agent uses the review model.

Different models have different blind spots. If the review model wrote the change (for example, Claude Opus reviewing work `implement-plan` did in Claude Code), warn the user that the review is not independent before continuing.

## Process

### 1. Parse arguments

Usage: `/code-review [fixed-point] [spec-paths...] [fix|comment] [model=<model>[:<effort>]] [poster-model=<model>[:<effort>]]`, in any order.

- The exact token `fix` turns on fix mode (step 8). The exact token `comment` turns on comment mode (step 7). Without either, fix is the default.
- A `model=` token sets the review model, and a `poster-model=` token sets the poster model. The part after a colon is the effort; without it, the effort is `high`. The review model defaults to `opus:high` and the poster model to `haiku:high`. For example, `model=sonnet poster-model=haiku:medium`.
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

### 5. Spawn the three sub-agents in parallel

Spawn all three together, and wait for every result before step 6. Each prompt contains:

- "Read and follow `<skill-dir>/references/<axis>-brief.md`. You are read-only: do not edit files."
- The review target: the diff file path, the commit list, and the relevant untracked files, which are part of the target and must be read in full.
- The **Finding format** section below, pasted in full.
- For **Standards** ([references/standards-brief.md](references/standards-brief.md)): the standards-source paths from step 4.
- For **Spec** ([references/spec-brief.md](references/spec-brief.md)): the spec paths or fetched contents from step 3.
- For **Technical** ([references/technical-brief.md](references/technical-brief.md)): nothing extra.

#### Finding format

Report only findings caused or made reachable by the review target, under 400 words:

- Each finding names a concrete, current issue, not a hypothetical one.
- Each finding is backed by source evidence, a test or reproduction, or a contradiction with a cited contract (standard, spec line, API, or schema).
- A standards or spec finding qualifies when the changed code breaks the rule or misses the requirement.
- Do not report pre-existing problems in nearby code that the change does not cause or make reachable.

Write each finding as:

```text
[Severity] path/to/file.ext:line
Issue: <what is wrong>
Why: <concrete failure, risk, or rule broken>
Evidence: <quoted hunk, test result, spec line, or cited standard>
Fix: <smallest safe fix>
```

Severity is one of:

- **Critical**: bug, security hole, data loss, or broken functionality. Blocks merge.
- **Required**: real defect or clear standards violation. Must be fixed before merge.
- **Consider**: worth doing, not required.
- **Nit**: minor and optional.

### 6. Verify and report

Do not forward sub-agent output mechanically. Check each finding against the review target and the surrounding code, then mark it:

- **accept**: real, and worth acting on in this change.
- **reject**: wrong, speculative, not caused by the review target, or pure taste. Note why in one line.
- **escalate**: needs a product, API, scope, or architecture decision from the user.

Do not reject a Standards finding because the plan, report, or ticket asked for that code. Only an exception the plan records as user-approved does that; otherwise accept the finding and note that the plan caused it.

Merge duplicates within an axis and keep the sub-agent's severity unless verification changes it. Keep the accepted and escalated findings as a numbered list; later rounds update it instead of rediscovering them.

Write every report and comment in plain, everyday language with short sentences.

Present the accepted findings under `## Standards`, `## Spec`, and `## Technical` headings, ordered by severity. Do **not** merge or rerank findings across axes. Follow with rejected findings (one-line reason each) and escalated ones.

End with:

- total accepted findings per axis, and the worst issue _within each axis_;
- **Ready to merge?** Yes | With fixes | No, with one sentence of reasoning.

### 7. Comment mode

Make no code changes, and replace step 6's report with the one in step 5 below. Asking for comment mode is the go-ahead to post, so run these steps without asking, except where one says to ask.

1. **Verify independently.** Spawn one fresh, read-only sub-agent. Its prompt contains the review target (as in step 5), your accepted findings, and the accept, reject, and Standards rules from step 6. It checks each finding against the code on its own and returns accept or reject with a one-line reason. The agreed findings are the ones you both accept. Post only those.
2. **Draft** one comment per agreed finding, in the format below. Order them Critical, Required, Consider, Nit. Drop Nits when there are more than three. End with one overall summary comment.
3. **Check the target.** Find the PR/MR for the current branch. If none exists, output the drafted comments for the user to paste and stop. If the review covered uncommitted changes, or the local `HEAD` differs from the PR/MR head commit, ask before posting: the comments would point at code reviewers cannot see.
4. **Post.** Spawn one fresh sub-agent with the drafted comments, the PR/MR number, and the platform. Its prompt starts: "Read and follow `<skill-dir>/references/posting-brief.md`." ([references/posting-brief.md](references/posting-brief.md))
5. **Report** to the user: the link to each posted comment, any post that failed, and the findings not posted (rejected by the verifier, or escalated) with one-line reasons.

````markdown
**`src/cart/CartService.php:88`**

Required: `applyDiscount()` reads `$cart->total` before `recalculate()` runs, so a coupon added in the same request applies to the stale total. Moving the call below `recalculate()` on line 91 fixes it, and a test adding a coupon and an item in one request would catch a regression.
````

- Write each comment to the code, not the author.
- Say what is wrong, why it matters, and the smallest fix.
- Cite only sources the PR/MR's readers can open: repo files, the ticket or spec, and public docs. Your skills are private to you, so never name a skill or point to "our standards" (for example `testing-standards` or `code-comments`). Give the concrete problem and its consequence instead. If a finding has no reason beyond a skill's rule, leave it out and list it in the report.
- If the fix is an exact small replacement, add a `suggestion` block (GitHub: ```` ```suggestion ````, GitLab: ```` ```suggestion:-0+0 ````).

### 8. Fix mode

After the report, send the accepted Critical and Required findings to one worker sub-agent to fix. Leave the fixes uncommitted.

- If any finding is escalated, ask the user to decide it and wait for the answer before launching the worker. Never send a finding to the worker while it needs a decision the user has not made. If the worker reports that a fix needs one, stop and ask the same way.
- Accepted findings that need no such decision are fixed without asking.
- The worker runs focused checks and the affected runtime journeys through the project's `verify-<app>` skill, retaining evidence after cleanup.
- If runtime verification is needed but no relevant skill exists, ask before creating one with `create-verification-skill`. Declined or unavailable setup is blocked verification.
- For fixes without runtime behavior, record verification as not applicable with a reason.

Then run a follow-up round. Refresh the snapshot with `review-scope.sh <base-sha> <scratch-dir>/review-<n>.diff`, and rerun only the affected axes. Their prompt carries the same items as step 5, the findings just fixed, and the other open findings from the list, with this instruction in place of the brief's full review: "Check only (1) whether each fixed finding is resolved, (2) whether the fix introduced a concrete defect in the code it touches, and (3) whether each listed open finding still stands. Do not re-review the rest of the change, and do not report new Consider or Nit items." Verify their findings as in step 6 and update the list.

Stop after three review rounds, or earlier when no Critical or Required finding remains. Do not spend a round on Consider or Nit items; list them for the user instead.

Before declaring completion, verify the final state yourself:

1. Refresh the snapshot with the base SHA, then inspect the final diff and the relevant untracked files.
2. Rerun the focused checks. If you cannot run one, say that its result is reported by the worker only.

Report the rounds, the findings fixed, the findings still open (including escalated and declined ones), the checks run with outcomes and who ran them, and runtime verification results with evidence paths. Report failed or blocked verification explicitly rather than assigning smoke checks to the user.

## Why separate axes

A change can pass one axis and fail another:

- Code that follows every standard but implements the wrong thing → **Standards pass, Spec fail.**
- Code that does exactly what the plan asked but breaks the project's conventions → **Spec pass, Standards fail.**
- Code that matches the spec and the standards but mishandles an empty list → **Technical fail.**

Reporting them separately stops one axis from masking another.

## Gotchas

- No `git diff` includes untracked files. List them in every prompt, or new files go unreviewed.
- A bare `git diff` shows only unstaged changes, and `git diff <ref>...HEAD` shows only commits, so either one silently drops staged fixes. Take every snapshot with `review-scope.sh`.
- The plan and report describe intent and claims. They are not proof; the Spec brief tells the sub-agent to verify them, so do not soften that.
- A false positive posted on a PR/MR costs trust. That is why comment mode adds an independent verifier on top of step 6.
