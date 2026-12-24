---
name: skill-creation
description: Use whenever creating, adapting, reviewing, or editing a skill or any SKILL.md file, even a small change, or turning a workflow, prompt, or notes into a skill.
---

# Skill Creation

A skill is documentation the model loads on demand. Every line costs context, and the description alone decides whether the skill is loaded at all. Apply the practices below when drafting or reviewing a skill.

## Anatomy

```
skill-name/
├── SKILL.md          required: frontmatter + instructions
├── references/       optional: docs loaded only when needed
├── scripts/          optional: deterministic code the model runs
├── assets/           optional: templates and files used in output
└── config.json       optional: setup answers saved from the user
```

Frontmatter fields:

```yaml
---
name: skill-name            # 1-64 chars, matches the parent directory; lowercase letters, numbers, single hyphens (none leading, trailing, or doubled); no XML tags, no "anthropic" or "claude"
description: Use when …       # required, 1-1,024 chars, no XML tags; keep it as lean as possible (see §1)
argument-hint: "[optional: what $ARGUMENTS should contain]"   # Claude Code only
disable-model-invocation: true   # optional, only the user may invoke it
---
```

## 1. The description is the trigger

The model reads only the name and description when deciding whether to load a skill. Write the description around the user's intent, not the implementation: "Use when creating a new article" beats "Article generation pipeline using the CMS API". Never write it in the first or second person ("I can help…", "You can use this to…"); it is injected into the system prompt, and a mixed point of view hurts discovery.

If `disable-model-invocation` is false or missing, the description is loaded into every session where the skill is installed, even when the skill is never used. Keep it as lean as possible: say only when the agent should use the skill, usually in one sentence. Leave out what the skill does, how it works, and lists of synonyms or example phrases.

Name the categories of intent that should activate the skill, including cases where the user does not say the obvious keyword. If a realistic neighboring task could trigger the skill by mistake, add a short exclusion. Tune the description from observed misses and false triggers rather than assuming a direction: aggressive wording makes current models over-trigger, so add urgency ("even a small change") only where real requests were missed. Put all "when to use" guidance in the description, not the body; the body is not read until after the decision is made.

If `disable-model-invocation` is true, only the user can invoke the skill. Describe its purpose and what it does instead of when to use it.

## 2. Build from real expertise

Do not let the model invent the skill's content. Source it from domain knowledge, runbooks, code reviews, past reports, and corrections made in earlier sessions. A skill generated from nothing encodes generic advice the model already has.

## 3. Spend context wisely

Keep SKILL.md under 500 lines (roughly 5,000 tokens). Anything longer raises cost on every invocation and degrades performance by crowding out the task itself. Assume the model is already very capable, and test each piece of content: Does the model really need this explanation? Can I assume it already knows this? Does this paragraph justify its token cost? Prefer one clear instruction over three overlapping ones. Length alone is not the defect, though: an unneeded line only wastes tokens, while an outdated one actively misleads.

Spend the lines on knowledge that pushes the model out of its default way of thinking, not on what it would do anyway. A frontend design skill, for example, earns its place by naming the specific visual defaults the current model reaches for and steering away from them.

## 4. Use progressive disclosure

Move large or rarely needed material into `references/`. Keep in SKILL.md only what every invocation needs. The model then loads a reference only for the tasks that require it.

- Link every reference file directly from SKILL.md, with one line saying when to read it.
- Reference bundled files with paths relative to the skill directory, using forward slashes.
- Do not link from one reference file to another. The model may preview a nested file only partially, for example with `head -100`, and miss content.
- If a reference file is longer than about 100 lines, start it with a short table of contents. The model then sees the full scope even when it reads only part of the file.
- Name files after their content, such as `references/form-validation-rules.md` rather than `doc2.md`, and organize directories by domain or feature.

When a skill covers several variants (frameworks, providers, environments), give each its own reference file and keep SKILL.md to the shared workflow plus selection logic.

## 5. Match freedom to fragility

Make each instruction as specific as the task is fragile.

- **Narrow bridge:** If only one path is safe, give the exact command and say what must not change: "Run exactly `scripts/migrate.sh`. Do not add flags."
- **Middle ground:** If a preferred pattern exists but details vary, give a template or parameterized pseudocode for the model to adapt.
- **Open field:** If many paths work, give a heuristic or a short list of priorities and trust the model.

Over-specifying an open field wastes context and breaks on cases the rules did not foresee; see "Keep safeguards proportionate" in §12.

## 6. Use deterministic scripts

Put code in `scripts/` for two reasons. First, narrow-bridge steps that must not be improvised, such as math, strict data transforms, or exact command sequences, need a script: natural-language instructions are re-interpreted on every run, while a script produces the same result every time. Second, small helper scripts let the model spend its turns on composition, deciding what to do next, instead of reconstructing boilerplate. Reuse existing project tools before adding a script, and keep general-purpose library code in the project rather than in the skill.

- Say whether the model should run the script ("Run `scripts/x.py` to …") or read it as reference ("See `scripts/x.py` for the algorithm"). Prefer running, because only the output uses context.
- Handle expected errors inside the script instead of failing and leaving the model to work them out.
- Make error messages specific enough to act on, for example "Field 'signature_date' not found. Available fields: customer_name, order_total, …".
- Give every constant a reason. Do not leave unexplained values like `TIMEOUT = 47`.
- List the packages the script needs and the command to install them. Do not assume they are installed.
- If an operation is batch or destructive, use plan, validate, then execute: the model writes a plan file, a script validates it, and only then are the changes applied.

## 7. Add feedback loops and test the skill

Number steps only where their order matters. For judgment work, state the goal, the constraints, and how to check the result; the model's own plan usually beats a scripted one.

If quality matters, add a loop: run the check, fix the cause, and run the check again. Continue only when the check passes. If a prerequisite is unavailable, or the same failure repeats with no new fix to try, stop and report the blocker. The check can be a script (§6) or a reference document the model compares its output against.

Test the skill itself, not only its output. In fresh sessions on the target model, run requests that should trigger it, requests that should not, and past failure cases, and compare the results with and without the skill. Keep the cases that catch regressions and rerun them after each change.

## 8. Provide templates and examples for output

When the response must follow a specific shape, put the template in `assets/` or inline it in SKILL.md and tell the model to fill it in. A concrete template reduces variance and hallucinated structure far more than a prose description of the format. Match the template's strictness to the need: say "Use this exact structure" for strict formats, or "a sensible default; adapt as needed" for flexible ones.

If the output depends on style, such as commit messages, give two or three deliberately varied input and output pairs, labeled as illustrative. The model copies their length, tone, and structure, so vary whatever is allowed to vary.

## 9. Write down gotchas

Add a Gotchas section once there are observed failures worth keeping. Gotchas are the highest-signal content in a skill: they come from real failure points, the mistakes the model would otherwise make again. Add a gotcha when a failure would recur across sessions, not just in the one session that hit it. When the model changes, re-test old gotchas and drop those that no longer reproduce.

Write a prohibition only for a failure you have seen on the current model; forbidding a mistake the model was not going to make can steer it toward that mistake. State the reason so the model can generalize instead of pattern-matching. Make each gotcha as specific as these:

- "The `subscriptions` table is append-only. The row you want is the one with the highest version, not the most recent `created_at`."
- "This field is called `@request_id` in the API gateway and `trace_id` in the billing service. They're the same value."
- "Staging returns 200 even when the Stripe webhook didn't actually process. Check `payment_events` for the real state."

## 10. Set up config

Some skills need context from the user before they can run; a standup skill, for example, needs to know which Slack channel to post to.

- Store setup answers in `config.json` in the skill directory.
- If the config is missing or incomplete, ask the user for the values and save them to the file.
- If the questions are structured or multiple choice, tell the model to use the `AskUserQuestion` tool.

## 11. Keep persistent memory

A skill can keep its own data between runs in an append-only log, JSON files, or a SQLite database. For example, a `standup-post` skill appends every post to `standups.log`, so the next run can tell what changed since yesterday. Store the data in a stable location. For plugin skills, use `${CLAUDE_PLUGIN_DATA}`, which points to a directory that persists.

## 12. Write plain, single-sourced instructions

Dense instructions get misread by the model and are hard for humans to maintain. Write for a reader who follows every word.

- **One rule per sentence.** Use bullets for parallel rules and reference data, and short prose for behavioral guidance that needs its reason. Avoid slash lists ("owner/parent/permissions") and "X means Y" chains that pack several rules into one line.
- **Use if/then for branches.** "If the write times out, read the doc before offering a retry" beats "Timeouts require read-before-retry."
- **Put the action first, then the reason.** The model generalizes from the reason; a bare rule gets pattern-matched.
- **Write at normal volume.** State each rule plainly instead of with CRITICAL, MUST, or NEVER; current models follow instructions literally, and emphasis makes them over-apply a rule. Reserve emphasis for one instruction you have seen being underweighted. Write requirements as requirements, because "try to" or "if possible" reads as permission to skip.
- **State each rule once.** Give it one home (gates and workflow in SKILL.md, mechanics in references) and link to it by name everywhere else. Restating a rule in several files lets the copies drift apart.
- **Use one term per concept.** Pick one word, such as "field", and use it throughout; do not mix "field", "box" and "element".
- **Give a default, not a menu.** Name one approach and add an alternative only for a specific case: "Use pdfplumber. For scanned PDFs, use pytesseract instead."
- **Avoid content that will go out of date.** Write the current method in the main text, not "before August 2025, use the old API"; move legacy behavior to a collapsed "Old patterns" section.
- **Let scripts carry the details.** If a script enforces a rule, the prose needs one line saying to run it, not a paragraph explaining what it checks.
- **Keep safeguards proportionate.** Each gate is one more thing the model has to track through the whole run. Ask what actually goes wrong if a gate is removed. Prefer one general rule ("verify after each write; never retry automatically") over a separate gate for every case. Scope any ask-first gate to named destructive, irreversible, or outward-facing actions, and let routine reversible steps proceed.

## Before finishing a skill

- The description of an auto-invoked skill says only when to use it, as briefly as possible. With `disable-model-invocation: true`, it says what the skill does.
- SKILL.md is under 500 lines and every paragraph justifies its token cost.
- Large or variant-specific material lives in `references/`, linked directly from SKILL.md.
- Fragile steps are scripts, not prose.
- Instructions are as specific as each step is fragile, and quality-critical steps loop until a check passes or a blocker is reported.
- Required output formats have a template, and style-dependent output has varied input and output examples.
- Any Gotchas section records failures actually observed, each with its reason.
- If the skill needs user context, it reads `config.json` and asks for missing values.
- Each rule appears in exactly one file, written as a plain sentence at normal volume with its reason.
- The skill has been run on should-trigger, should-not-trigger, and past-failure cases.
