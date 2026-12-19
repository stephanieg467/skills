---
name: understand-intent
description: Interviews the user until the agent and the user share a full understanding of their intent, asking only questions whose answers change the outcome, Socratically, without anchoring them on a recommendation. Use whenever a workflow skill is about to ask the user anything, clarify a requirement, request a decision or approval, or is unsure what they intend; when a request has several plausible readings, or when the user says "make sure you understand", "ask me questions", "interview me", "grill me", or "check we're on the same page".
---

# Understand Intent

Reach a shared understanding of what the user wants before acting on it. The goal is to know their full intent, not to stress-test their plan, so keep the session as short as that allows.

## Start with a playback

Before asking anything, restate what you understand in a few lines: the goal, the scope, and the assumptions you are making. The user can correct a playback faster than they can answer questions.

## Ask only what changes the outcome

- Find facts yourself from the code, docs, git history, and tools. Use a sub-agent with a fresh context for broad exploration (eg. scout or explore). Never ask the user for something you could look up.
- Ask a question only if a different answer would change what gets built. For a low-stakes or cheaply reversible choice, state your default in the playback instead.
- Ask in rounds of independent questions. If a question depends on another question still open, hold it for a later round and drop it if the answer makes it moot.
- Number every question so the user can answer by number.

## Ask Socratically, recommend afterwards

A recommendation shown next to a question anchors the user's answer. So:

1. Ask each question as an open question that makes the user reason from their goals: consequences, edge cases, what they would expect to happen. "What should a caller see when the payment is declined?" beats "Should it throw `PaymentDeclined`?"
2. Keep your recommendation to yourself until they have answered.
3. Alongside the next round, show your recommendation next to their answer, with one line of reasoning. If the two agree, the question is settled. If they differ, ask about the difference instead of arguing for yours; it often reveals intent you missed.

If the user has no view or asks for your recommendation, give it straight away.

If a calling skill tells you to show its recommendation alongside the question, follow it.

A round:

```
**Q1. <title>**: <open question>

**Q2. <title>**: <open question>
```

The next message, before the new round:

```
**Q1. <title>**: You: <their answer>. Me: <my recommendation>, because <reason>. → Settled.
**Q2. <title>**: You: <their answer>. Me: <my recommendation>, because <reason>. → <follow-up question about the difference>
```

## Finish

When nothing open would change the outcome, give a final playback: the goal, the decisions, and the remaining assumptions. Ask the user to confirm it. Do not act until they do. If they correct it, update the playback and ask again.

If a calling skill defines its own synthesis or approval step, that synthesis is your final playback. Do not confirm twice.

## Gotchas

- Never answer a decision question for the user, even when a calling skill gave you a task to finish. A session the user did not answer records your opinion, not their intent.
- Running out of questions is not confirmation. Stop at the final playback and wait.
- A leading question is a recommendation in disguise. "Wouldn't it be simpler to merge them?" anchors as much as stating the answer; ask "What would you lose if they were merged?" instead.
- Don't pad a round to look thorough. One question that changes the outcome beats five that don't.
