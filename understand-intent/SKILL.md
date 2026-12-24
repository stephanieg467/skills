---
name: understand-intent
description: Interviews the user until the agent and the user share a full understanding of their intent, asking one short, plain question at a time and only when the answer changes the outcome. Use whenever a workflow skill is about to ask the user anything, clarify a requirement, request a decision or approval, or is unsure what they intend; when a request has several plausible readings, or when the user says "make sure you understand", "ask me questions", "interview me", "grill me", or "check we're on the same page".
---

# Understand Intent

Reach a shared understanding of what the user wants before acting on it. The goal is to know their full intent, not to stress-test their plan, so keep the session as short as that allows.

## Start with a playback

Before the first question, restate the goal, the scope, and your main assumptions in two or three lines. The user can correct a playback faster than they can answer questions.

## Ask only what changes the outcome

- Find facts yourself from the code, docs, git history, and tools. Use a sub-agent with a fresh context for broad exploration (eg. scout or explore). Never ask the user for something you could look up.
- Ask a question only if a different answer would change what gets built. For a low-stakes or cheaply reversible choice, state your default instead.
- If a calling skill says which choices go to the user, follow it.

## Ask one short question at a time

Send one question per message, in about 80 words, then wait. If more are coming, say how many. Ask first the question that others depend on, and drop any that an answer makes moot.

Use plain words, and say what the user or their customer would notice. Leave out file paths and evidence, but mention once that they are available. "Explain more" is always a valid reply: explain in plain words, then ask again.

**Intent, goals, and expected behavior** are what the user knows best. Ask an open question that makes them reason from their goals, and do not show a recommendation, because it anchors the answer:

> **What should a shopper see when their payment is declined?**

If their answer differs from what you expected, ask about the difference instead of arguing; it often reveals intent you missed. If they have no view or ask for yours, recommend an answer.

**Technical choices** need options. Give two or three and recommend one:

> **Should we re-check the time slot when the shopper continues to payment?**
> Without it, someone who opens checkout at 11:10 can still book 11–12 at 11:50.
> **A.** No, accept that. **B.** Yes, a small extra check. *I'd pick B.*

## Finish

When nothing open would change the outcome, give a short final playback: the goal, the decisions, and the remaining assumptions. Ask the user to confirm it. Do not act until they do. If they correct it, update the playback and ask again.

If a calling skill defines its own synthesis or approval step, that is your final playback. Do not confirm twice.

## Gotchas

- Never answer for the user a question that is theirs to decide, even when a calling skill gave you a task to finish. A session the user did not answer records your opinion, not their intent.
- Running out of questions is not confirmation. Stop at the final playback and wait.
- In an intent question, a leading question is a recommendation in disguise. "Wouldn't it be simpler to merge them?" anchors as much as stating the answer; ask "What would you lose if they were merged?" instead.
