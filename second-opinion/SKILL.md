---
name: second-opinion
description: Has the other coding agent (Pi when in Claude Code, Claude when in Pi) debate open design questions or review a finished implementation plan, then sorts the results into what the user must decide and what is decided for them. Use when another skill calls for it, or when the user asks for both agents to debate a design or review a plan. Not for code review or for handing other work to Pi.
---

# Second Opinion

Settle what two agents can settle, so the user only answers what is theirs to decide.

## Reach the other agent

- If the `claude_agent_spawn` tool is available, you are in Pi. Ask Claude through the `claude-agent-sdk` skill.
- Otherwise, ask Pi through the `pi-subagent` skill.

Each call starts a fresh session, so put everything it needs in the task: the ticket text, evidence with file paths, constraints, and the project directory. Every task also says:

- Work read-only.
- Do not delegate further.
- Follow the global and project `AGENTS.md` or `CLAUDE.md`, and load these skills: `testing-standards` if tests are involved, plus every skill that matches the project or files, such as `typescript-best-practices` or `drupal-knowledge`. Name them in the task.
- Report which standards and skills you loaded.

A claim about a standard the other agent did not load needs your own check.

If the other agent is unavailable or a call fails, say so in one line and continue alone. Label the affected results "one agent's opinion". Never replace it with a sub-agent of your own kind, because that is not an independent view.

## Debate mode: open questions

Use at most two calls.

1. Write down your own answers and reasons first. Then send the evidence, constraints, and questions, and say that you are withholding your answers. Ask for answers with evidence, and for any question or premise that looks wrong.
2. Send both sets of answers and your objections to its answers. Ask it to attack yours, defend or change its own, and challenge what you both assumed. Check its objections before you change an answer.

A point counts only with evidence: a file and line, a source, or a named standard. Neither side concedes just to agree. Whatever is still disputed goes to the user.

## Review mode: a finished plan

Make one call. Send the plan's path and its sources, and ask for broken standards, needless complexity, and needless tests. Check each finding yourself and apply the ones that hold up. Report the rest in one line each. Do not debate.

## Sort the results

**Always ask** the user when a choice:

- departs from the ticket, including dropping or postponing a requirement;
- changes what users or editors see in a way the ticket does not state;
- adds work outside the ticket;
- is hard to undo;
- breaks or needs an exception to one of the user's standards;
- is still disputed.

Agreement between the agents never removes an item from this list. If the case for a choice rests on how something is set up today, say so in the question, because the setup itself may be wrong.

**Decided for you** is everything else that affects what gets built. Show it as one numbered line per choice, in plain words, with the reason and any assumption only the user could confirm:

```markdown
**Decided for you** (reply "explain 1" or "change 2")
1. <choice>, because <reason>.
2. <choice>, because <reason>.
```

If the user changes one, their version is settled. Rework only what depends on it.
