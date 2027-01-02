---
name: plan-implementation
description: Creates a decision-complete implementation plan from a tracker ticket or free-form feature request. Inherits approved architecture, gathers targeted codebase evidence, asks only what the user must decide, defines focused validation, and has the other agent review the plan.
argument-hint: "[ticket key/URL (fetched from your tracker), or a free-form feature description]"
disable-model-invocation: true
---

# Plan a New Task

## Feature: $ARGUMENTS

Create an implementation plan, not code. The plan should be decision-complete and usable in one pass while remaining concise. Include only evidence, decisions, tasks, and validation that can change implementation.

## Resolve the Input

`$ARGUMENTS` is either a tracker ticket or a free-form feature description.

- **Tracker ticket:** Fetch it before planning. Read its acceptance criteria and ticket-specific context, then follow relevant links to its epic and approved architecture. Never plan from a bare key.
- **Free-form description:** Plan directly from the description and supplied references.

Reading a remote resource does not authorize editing or publishing it.

## Inherit, Don't Re-decide

Treat approved architecture, including the answers in its Planning Handoff section, accepted ADRs, repository standards, and relevant epic-level decisions as constraints. Plan the ticket-level implementation: affected contracts and files, local patterns, dependency order, tests, and acceptance evidence.

Do not reopen inherited decisions without new evidence or explicit user direction. If the request requires a deviation, ask before diverging.

## Asking the User

Ask the user for anything you need through `understand-intent`. `second-opinion` decides what to ask; `understand-intent` decides how.

## Workflow

### 1. Establish Intent and Boundaries

Record:

- the problem and required behavior;
- concrete acceptance criteria;
- explicit non-goals and adjacent work that is out of scope;
- inherited architecture and constraints;
- affected systems and contracts.

Do not add generic user stories, metadata, or business analysis unless they clarify implementation.

### 2. Gather Targeted Codebase Evidence

Start with search; use scout or explore subagent to locate relevant symbols, callers, tests, configuration, and documentation. Follow with targeted source ranges. Read a full file only when it is small or when its complete lifecycle or contract is necessary.

Investigate only evidence that can affect the implementation approach, including:

- the existing seam or pattern to extend;
- affected caller/callee, schema, persistence, or registration contracts;
- project-specific standards from `AGENTS.md`, `CLAUDE.md`, or equivalent instructions;
- relevant dependency versions and local integration patterns;
- focused test examples and available validation commands;
- existing project-local verification skills and feature-map journeys for the affected behavior.

Link findings to `path:line-line` ranges or named symbols and summarize why each matters. Do not embed large source excerpts or require broad repository reads. The implementer may inspect additional targeted context to verify current code and task sanity.

Require concise, source-linked findings and verify load-bearing claims.

Before designing, load every available skill whose description matches the files the plan will touch or the kind of change, even when the workflow or upstream docs do not name it:

- `understand-intent` and `second-opinion`, always;
- the language skill for the touched files (e.g. `typescript-best-practices` for `.ts` and `.tsx`);
- the platform or framework skill (e.g. WordPress, Drupal);
- `testing-standards`, if the plan adds or changes tests;
- `code-comments`, if the plan adds or changes functions or modules;
- design vocabulary, if the plan adds or reshapes modules or seams.

Treat their rules as constraints on the plan, not background reading. Check every planned decision, especially each test's level, seam, and setup, against the loaded rules before writing it into a task. If the best approach would break a rule, raise it as a question in step 3. A plan may prescribe an exception only after the user approves it explicitly, and must record it under Inherited Decisions.

### 3. Settle Open Choices — Gate

Sort every choice that would change implementation with the lists in `second-opinion`, without a debate. Ask the user its always-ask items and wait for the answers. Decide the rest yourself, and record each one with its reason under Approach.

After `decide-architecture`, the user has already answered these questions, so ask only about a new always-ask item.

If the user declines to decide, record the proposed default as an explicit assumption with its impact. Do not finalize a plan while an unresolved product, architecture, security, or scope decision could materially change the work.

### 4. Research Externally Only When Needed

Use external research only when a material implementation fact remains unresolved after checking inherited decisions, repository code, and local documentation. Prefer official primary sources and link the exact relevant section. Omit research that does not change the plan.

### 5. Design the Implementation

Choose the smallest approach consistent with inherited architecture and repository patterns. Address only relevant concerns:

- contract and data-flow changes;
- error, authorization, security, concurrency, and compatibility behavior;
- dependency order and independently executable work;
- critical tests and focused automated checks;
- agent-run runtime verification through the project's `verify-<app>` skill, with journeys and observable results tied to acceptance criteria;
- prerequisites that block verification or genuinely require human access or judgment.

If runtime verification is needed but no relevant skill exists, ask before adding a `create-verification-skill` setup task, unless Planning Handoff already answers it. Planning does not generate or drive the app. If setup is declined, record runtime verification as blocked rather than silently assigning smoke checks to the user. If an existing map lacks a required journey, include a scoped map or harness update task.

Make consequential choices and rationale explicit. Avoid speculative extensibility and unrelated refactors.

### 6. Write the Plan

Use the structure below adaptively. Omit empty or irrelevant sections rather than filling them with boilerplate.

```markdown
# <Feature Name>

## Intent and Scope

<Required behavior, user-visible outcome, and explicit non-goals.>

## Acceptance Criteria

<Specific, observable criteria tied to the request.>

## Inherited Decisions

<Approved architecture, ADRs, repository rules, and contracts this work must preserve, with links.>

<Skills loaded, e.g. language, platform, testing, design.>

<Approved exceptions to a skill's rule: the rule, the reason, and the user's approval. Omit when none.>

## Implementation Evidence

- `path/to/file.ts:20-48` (`symbolName`) — <pattern or contract and why it changes the implementation>
- `path/to/test.ts:75-110` — <relevant test pattern>
- [Official documentation section](https://example.com/docs#section) — <material behavior confirmed>

## Approach

<Concise solution shape, affected contracts/data flow, key decisions, and rationale.>

## Tasks

### 1. <Dependency-ordered task>

- **Files:** <files to create, update, or remove>
- **Change:** <concrete behavior and contract details>
- **Pattern:** <targeted source reference to follow>
- **Constraints:** <gotchas, compatibility, security, or error behavior when relevant>
- **Acceptance:** <criteria advanced by this task>
- **Validate:** `<focused command>` — <what passing proves for this task>

### 2. <Next task>

- **Depends on:** <only when dependency is not obvious>
- **Files:** <paths>
- **Change:** <concrete behavior>
- **Acceptance:** <criteria advanced>
- **Validate:** `<focused command>` — <what passing proves>

## Validation

### Focused Automated Checks

- `<targeted command>` — <behavior or affected surface it validates>

### Runtime Verification

- **Skill:** <project-local verify skill path, or approved setup task>
- **Journeys:** <feature-map paths and affected entry points tied to acceptance criteria>
- **Expected results:** <observable outcomes and side effects; mark any you could not check as a prediction>
- **Evidence:** <artifacts to capture using the skill's evidence convention>

### Verification Blockers

- <unmet prerequisite, affected criterion, and what would unblock it; omit when empty>

## Assumptions and Deferred Items

<Explicit non-blocking assumptions, excluded follow-ups, and resolution triggers. Omit when empty.>
```

Tasks must be concrete enough to execute without reopening settled decisions. Group tightly related edits when that is clearer than artificial file-by-file or independently testable tasks. Include dependency ordering only where it affects execution.

Give every task a **Validate** command that the implementer runs before starting the next task. Use the fastest check that proves this task works, such as its targeted test. If no behavioral check exists until a later task lands, use a static check of the touched files (lint, type check, or syntax check) rather than leaving the field empty.

Validation should match the change's risk and repository conventions. Prefer targeted tests, linting, type checks, builds, or static checks for affected surfaces. Do not require broad suites or full-map maintenance audits by default. Plan agent-run runtime verification for changed user-facing behavior, separately from focused automated checks. For changes with no runtime behavior to exercise, record runtime verification as not applicable with a reason. Never imply that a planned or blocked journey has passed.

## Output

Default filename:

`.claude/plans/{kebab-case-descriptive-name}.md`

Follow an existing plan location when the repository defines one. Do not overwrite an existing plan without confirmation. Plan files are working artifacts; do not commit them unless explicitly authorized.

Before writing, verify that:

- every always-ask item is answered or recorded as an assumption, and every other choice is decided;
- inherited architecture and repository standards remain intact;
- every matching skill was loaded, and no task breaks one of its rules except through a recorded, user-approved exception;
- tasks are concrete, scoped, and dependency-aware;
- every task has a Validate command;
- evidence links target the relevant source ranges or symbols;
- acceptance criteria are observable and mapped to the planned changes;
- automated checks are focused, runtime journeys cover the affected behavior, and verification blockers are explicit;
- the plan does not require unrelated refactoring or broad reading.

After writing, run `second-opinion` in review mode once. If a finding raises a new always-ask item, ask it before finishing.

Then report to the user in a few short lines, omitting what is empty:

- the plan path and the approach in one sentence;
- the "Decided for you" list, with only choices they have not seen;
- review findings you did not apply, one line each, or that the review did not happen;
- risks and verification blockers that matter;
- the next command, `/orchestrate-implementation --plan <absolute-plan-path>` in Claude Code or `/skill:orchestrate-implementation --plan <absolute-plan-path>` in Pi, whichever is running, unless `decide-architecture` is running this skill and continues by itself.

## Gotchas

- Listing a skill under Inherited Decisions does not mean the plan follows it. A plan that claimed to apply `testing-standards` still told the implementer to export an internal function so a test could reach it, which that skill forbids, and both the implementer and the reviewer treated the plan as permission. Check each test task against the skill's rules, not just its name.
- Language skills such as `typescript-best-practices` trigger on writing `.ts` files, which planning never does. Load them anyway when the plan's tasks will touch those files, because their rules shape contracts and types in the plan.
