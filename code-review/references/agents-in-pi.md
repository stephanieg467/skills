# Running the Agents in Pi

## Review axes

Run the axes as named agents through the `subagent` tool, in every round:

| Axis | Agent |
| --- | --- |
| Standards | `code-reviewer` |
| Spec | `spec-reviewer` |
| Technical | `code-reviewer`, as a separate invocation |
| Security | `code-reviewer`, as a separate invocation |

If only `subagents_enable` is visible, call it first; `subagent` works from the next request. Then launch every axis in one call:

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
- The call's `args` are limited to 16 KiB in total, so pass long material as file paths.
- The run is in the background, and its completion wakes you.
- A rejected launch, such as one with a mistyped `cwd`, is a failed axis too. Correct the call and use its retry, even if the tool's own guidance says to stop after a failed launch.
- Do not replace a failed axis with another agent or model, `claude_agent_spawn`, or a `pi` shell command.

## Claude workers

Start the fix worker, comment verifier, and comment poster with `claude_agent_spawn`, setting `model`, `reasoning_effort`, and `working_dir` to the absolute repo path. Then call `claude_agent_wait`.

Pi refuses to start a Claude worker in a folder the user has not trusted. Do not grant trust yourself. The other agent is then unavailable for decisions too. Report the work the worker would have done as not done, with "trust `<repo path>` in Pi" as the action needed.

## PR/MR description

Call `claude_agent_spawn` with `model: "haiku"`, `reasoning_effort: "high"`, and `working_dir` set to the absolute repo path, then `claude_agent_wait`. Use this prompt:

```text
Read and follow <absolute path of pr-mr-description's SKILL.md> yourself, with these arguments: <arguments>
Change only the PR/MR description. Do not edit files in the repo, commit, push, or change the title, target, or state.
Report what you changed, or that the description was already accurate, plus anything you could not confirm.
```
