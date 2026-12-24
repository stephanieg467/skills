---
name: decide-architecture
description:
  'Decides the high-level code architecture for an initiative (PRD, ticket,
  epic, URL, or idea). Debates open questions with the other agent, asks the user
  only what is theirs to decide, and after approval carries the work through
  planning and implementation to a merge request.'
disable-model-invocation: true
---

# Decide Architecture

Decide the high-level architecture for an initiative and get the user's approval before writing anything. Act as a pragmatic staff architect: prefer simple, reversible, familiar designs that fit the stated goals.

## Contract

Accept an approved PRD, a tracker issue or epic, a URL, or a free-form idea, plus optional reference documents.

The architecture document covers solution shape, module responsibilities, domain and data ownership, seams, interfaces, data flow, trust boundaries, and major contracts. It must never contain:

- file-by-file edits or project structure changes;
- tasks, sequences, or implementation phases;
- migrations or rollout procedures;
- test commands or testing plans.

Brownfield compatibility constraints may be recorded, but their execution belongs downstream.

If product intent is too unclear to judge architectural fitness, explain the blocking ambiguity, recommend `create-prd`, and stop. Sufficient intent covers the problem, goals, required behavior, scope or non-goals, and architecture-driving constraints. Record non-blocking product unknowns; never fill them in.

Never write the architecture document before approval.

## Information Ownership

- **Discoverable facts:** investigate them with the repository, references, integrations, or subagents.
- **Choices:** `second-opinion` defines which ones the user is always asked and which are decided for them.
- **Unavailable facts:** label them unknown, research them, defer the dependent decision with a trigger, or propose a spike. Never invent them.

Attach evidence (repo paths, document titles, links, tool results, primary sources) to the decision it informs, and mark inferences as inferences. Verify load-bearing findings directly before relying on them.

## Skills to Load

Load each skill below when its condition applies, even if the input does not mention it:

- `understand-intent` — always, at the start. It decides how to ask.
- `second-opinion` — always, at the start. It decides what to ask, and runs the debate with the other agent.
- `domain-modeling` — before reading or proposing changes to `GLOSSARY.md`, `GLOSSARY-MAP.md`, or ADRs. It owns their formats and the test for when a decision deserves an ADR.
- `codebase-design` — when a decision adds or reshapes modules, interfaces, or seams. Use its deep-module vocabulary in options and recommendations.
- `research` — when a consequential decision depends on current external facts such as pricing, limits, or vendor guarantees.
- `jira` — to read a ticket or epic input, and to create approved spike tickets.
- Any platform or framework skill whose description matches the target system (e.g. `drupal`). It defines the inherited conventions brownfield decisions must respect.

## Workflow

Whenever you need anything from the user (an answer, a clarification, a decision, or an approval), or you are unsure what they intend, ask through `understand-intent`, end the turn, and wait.

### 1. Orient

1. Read the conversation and every supplied input. If the input is a tracker resource or URL, read it through an available integration; if it is inaccessible, ask for an accessible copy.
2. Record known intent, sourced constraints, assumptions, unknowns, and the requested destination.
3. Determine whether the initiative targets a repository or an existing system.
4. Derive a tentative initiative name and kebab-case slug.
5. Apply the product-intent gate from the Contract.
6. Look at the affected code just far enough to judge its size.

**If the work is small** (for example one repo, no new module or contract, cheap to undo), say so in a line or two, state the exact change, and offer to skip the architecture process and make the change directly. Ask only what an always-ask item requires. If they accept, implement it with the skills that match the files, run the focused checks, and leave it uncommitted. If they decline, continue with step 2.

### 2. Load Domain Documentation and Existing Decisions

1. Load domain documentation the way `domain-modeling` describes: use `GLOSSARY-MAP.md` to find the relevant `GLOSSARY.md` files, or read the root `GLOSSARY.md`.
2. If no relevant glossary exists, keep a small provisional vocabulary in the session and continue. Never treat a provisional or disputed term as canonical.
3. Read architecture docs and ADRs that constrain this initiative. Use search and repository organization to find them; do not read every ADR.
4. Treat canonical terms and accepted ADRs as inherited constraints unless the user reopens them. If the repository shows a decision was superseded, follow the repository.

### 3. Classify Greenfield or Brownfield

Infer the mode from the initiative and workspace. Ask only if it cannot be inferred.

**Brownfield:** Launch at most one Explore subagent (`scout` in pi) with a narrow brief, and require a compressed evidence report at the architecture level, not a file inventory. It should establish:

- current system shape and module seams;
- domain and data ownership;
- major interfaces, contracts, and data flows;
- integration and trust boundaries;
- operational conventions;
- compatibility and coexistence constraints;
- extension points and coupling that affect the initiative.

Do not repeat its broad reconnaissance yourself. Sort findings into **inherited decisions** (not reopened), **new decisions** (required by this initiative), and **proposed deviations** (always asked). Do not reopen inherited architecture merely because another design looks cleaner.

**Greenfield:** Explore the solution space from the initiative's goals and constraints, comparing only plausible approaches. Do not choose a technology without evidence that it fits the environment, budget, and team familiarity.

Investigate only facts that can change the option set or a recommendation.

### 4. List the Open Choices

Internally, list the open choices and what each depends on. For each, keep the evidence, the material options, your preferred answer, and its consequences. Include the ticket-level choices planning would otherwise raise later: scope boundaries, competing code patterns, failure behavior, measurable acceptance, exceptions to a standard, and whether to set up a missing runtime verification skill.

Do not explore branches that cannot affect this initiative, and do not invent alternatives for obvious or cheaply reversible choices.

If a proposal conflicts with an existing ADR, treat the deviation as an always-ask item. Never edit, deprecate, or reinterpret the existing ADR.

### 5. Debate

Settle the open questions through `second-opinion` in debate mode, then sort the results as it describes.

### 6. Ask Everything in One Sitting

Ask the always-ask items one after another through `understand-intent`, in dependency order, with no other work in between. If there are none, go on. Include anything that would interrupt the work after approval, such as a side effect from step 8 or uncommitted changes on the default branch.

Record each answer and its consequences. If an answer opens a new choice, sort it yourself without another debate. Accept `unknown` and `defer` as answers.

**Spikes:** Offer a spike as an option when focused evidence can resolve an uncertain or expensive-to-reverse decision. Define it with [assets/spike-template.md](assets/spike-template.md). Never run a spike automatically.

### 7. Audit Coverage

Do this internally, and tell the user only about a gap that matters. Mark each category **covered** or **not relevant**, with a brief reason:

- intent, goals, non-goals, and constraints;
- system context and solution shape;
- domain concepts, lifecycle, and data ownership;
- modules, responsibilities, interfaces, and seams;
- integration boundaries and contracts;
- authentication, authorization, secrets, and trust boundaries;
- technology and build-versus-buy choices, when consequential;
- reliability, privacy, performance, scalability, and operational constraints;
- for brownfield work, compatibility and coexistence constraints a later rollout must honor;
- risks, unknowns, and spikes.

Ask for approval only when no architecture-blocking decision is open, every deferral has a resolution trigger, and every spike has a measurable decision rule.

### 8. Require Approval

Send this message and wait. Keep the summary to about five lines, because the detail goes in the document. Omit lines that do not apply.

```markdown
**<Initiative>**
- Your choice: <an answer that went against the recommendation, stated neutrally, without arguing it again>
- Different from the ticket: <departure>
- <what will be built, in one or two plain lines>
- <a gap, assumption, or blocking spike that matters>

<the "Decided for you" list from `second-opinion`>

**Reply "approve"** and I will write the architecture document, plan the work, build and commit it on `<branch>`, push that branch, and open a merge request into `<target>`.
Reply "approve, stop after the document" to get only the document.
```

- `<branch>` is the current branch. If that is the default branch, name a new one that includes the ticket key.
- `<target>` is the repo's default branch, unless the work belongs to an epic branch.
- In Pi, the approve line ends after "plan the work", followed by "and give you the command that builds it in Claude Code".
- If the status will not be Accepted, offer only the document.

The original request is not approval. If the user corrects something, show only what changed and ask again. Use exactly one status:

- **Accepted** — approved, and no blocking spike remains.
- **Provisional — blocked by `<spike>`** — approved, but named spikes block final decisions. State in the document how to resume: bring the spike evidence, apply its decision rule, re-audit affected branches, and request approval for any change.
- **Proposed** — only when the user explicitly asks for an unapproved draft.

**Side effects:** Approval covers only what the message names. Each of these needs its own yes:

- overwriting or updating an existing target file;
- making explicitly resolved terms canonical in a `GLOSSARY.md` (creating a new one needs its own approval);
- creating an ADR, including one that supersedes a deviated ADR;
- publishing to Confluence or editing a tracker resource;
- creating Jira tickets, which this skill limits to approved spikes.

Reading a remote resource grants permission to read only.

### 9. Write

Follow the repository's architecture-document convention if one exists. Otherwise write `docs/<kebab-case-initiative>.architecture.md`.

1. Unless the user stopped at the document, create the new `<branch>` in every affected repo that is on its default branch, because `implement-plan` stops on a default branch with uncommitted files such as this document.
2. Recheck that the target does not exist, or that updating it was approved.
3. Fill in [assets/architecture-template.md](assets/architecture-template.md) with only the approved content. Adapt headings but do not drop required content.
4. Link glossaries and ADRs instead of copying them. ADRs link back to this document instead of duplicating its analysis.
5. Re-read the draft against the Contract. If fixing a violation would change an approved decision, return to the user instead of guessing.

### 10. Run Through

If the user stopped at the document, or the status is not Accepted, report its path and status in a line or two, with any deferred or spike-blocked decision. If it is Accepted, add the next command: `/plan-implementation <document-path>`. Then stop.

Otherwise continue without asking again. The next two skills cannot be invoked as skills, so read each SKILL.md and follow it, using the input below wherever it says `$ARGUMENTS`. Find it at `../<skill-name>/SKILL.md` relative to this skill's directory, or else in your other skill folders. If it is missing, stop and say which skill to install.

1. `plan-implementation`, with the ticket and the architecture document's path.
2. `orchestrate-implementation`, with `--plan <absolute-plan-path>`, plus `--target <target>` if that is not the default branch. It needs Claude Code's subagents, so in Pi, stop here and give the user the full `/orchestrate-implementation …` command to run in Claude Code from the project directory.

During the run, stop only for a new always-ask item or where those skills say to stop. Ask it, then carry on from the same point.
