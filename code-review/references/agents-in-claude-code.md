# Running the Agents in Claude Code

## Review axes

Claude usually wrote the code, so GPT reviews it. Run one `pi` process per axis, in every round.

1. Take the model from `model=`, or else use `openai-codex/gpt-6.1-sol` at `high`. Confirm the exact ID is in `pi --list-models "<model-id>"`. If an ID from `model=` is missing, stop and report it, as with a bad fixed point.
2. Start every axis in one message, each as its own Bash call with `run_in_background: true`. Use the command shape from the `pi-subagent` skill, and save the output:

   ```bash
   cd "<absolute repo path>" &&
   pi --print --no-session --model "<provider>/<model-id>" --thinking "<effort>" \
     >"<scratch-dir>/review-<n>-<axis>.md" 2>"<scratch-dir>/review-<n>-<axis>.err" <<'PI_TASK'
   <prompt>

   Do not delegate further.
   PI_TASK
   ```

3. When every process has finished, read each output file. An axis failed if its process exited nonzero, or if its output is empty or reports an error instead of findings.

### If Pi cannot run

Pi cannot run when the command is missing, it is not logged in, the default model is not listed, or every axis fails even after its retry. Then run each axis as a fresh `Agent` call on the worker model with the same prompt. Say in the report that the review was not independent, because Claude reviewed it instead of GPT.

If only some axes fail, do not use this fallback for them.

## Claude workers

Start the fix worker, comment verifier, and comment poster with the `Agent` tool: `subagent_type: "general-purpose"`, plus `model` and `effort`. Name the absolute repo path in the prompt, because `Agent` has no setting for it. If a call returns only an agent ID, wait for its completion notification.

## PR/MR description

Invoke the `pr-mr-description` skill. It starts its own Haiku sub-agent, so do not wrap it in another one.
