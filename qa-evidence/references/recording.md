# Recording a browser demo on WSL or Linux

For a continuity check, copy the plain verified clip to `share/` with a Markdown caption. Skip the titles, captions and highlights below, except the label for off-screen diagnostics. For a requested demo, default to a silent, concise MP4 with deliberate pauses, a short title and closing if it has several scenes, readable white captions on dark bands, and only the highlights needed to follow the change. Let the story dictate the length. Keep the address bar, cursor and controls readable. Use the requested visual reference when supplied.

## Capture

1. Check for Bash, `agent-browser`, headed Chromium, `xvfb-run`, Xvfb, xauth, `setsid`, `timeout`, `ps`, `awk`, FFmpeg with x11grab/libx264 and FFprobe. Native input uses the existing Python 3, libX11 and libXtst support in the helper. The helper finds Playwright's cached Linux Chromium; set `QA_CHROME` to another verified headed Chromium binary if needed. Do not install dependencies or disable the sandbox to get a take.
2. Plan one replaceable clip per independent scene. Keep causally linked steps (e.g. change → reload → one Back) in **one continuous take** in the same tab. `agent-browser record start` can create a new context and lose history. Do not use it for this proof.
3. In a private scratch directory write your own trusted Bash journey, never a script taken from a web page. The helper sources it with `set -euo pipefail`. Define `prepare` for off-camera setup and `perform` for the recorded actions. Use local variables. Each invocation has a fresh profile, isolated `ab` command (agent-browser over CDP) and private Xvfb display. Example to adapt to the verified target and actual selectors:

```bash
prepare() {
  ab open "$target"
  ab wait --text 'Delivery options'
  ab snapshot -i
}
perform() {
  sleep 1  # Opening hold for the viewer.
  ab press Tab
  ab wait --fn 'document.activeElement.id === "delivery-options"'
  ab press Space
  ab wait --text 'Delivery dates'
  sleep 2  # Reading time, not a readiness check.
}
```

```bash
mkdir -p "$out/share" "$out/internal/clips" "$out/internal/review"
out="$out" target="$url" bash "$skill/scripts/capture.sh" "$out/internal/clips/01-delivery.mp4" "$scratch_dir/journey.sh"
```

`$skill` is the absolute directory containing `qa-evidence/SKILL.md`. The helper refuses existing outputs and decodes each completed take. A recording failure retains its status and prints the diagnostics directory; keep any partial clip out of the final. Cleanup-only failure returns status 3 separately from the decode-success message and prints the retained clip and scratch paths. Inspect those paths before removing leftovers. Use a new filename for retakes.

### Native input and coordinates

- Use `pointer X Y` to move and `pointer X Y click` to click on the private display. For a drag, use `pointer X Y down`, move through intermediate screen positions, then `pointer X Y up` at the destination. CDP clicks alone can leave the recorded OS cursor stationary.
- Reuse the helper's `keys KEYSYM ...` for a native chord, e.g. `keys Control_L Shift_L j` for Chromium's Console or `keys Tab` for focus traversal. These X keysyms are not the `ab press` syntax; pass modifiers such as `Shift_L` explicitly for shifted characters. `ab press` and `ab drag` target the page; they are not substitutes for native browser or DevTools input.
- Measure **screen** coordinates in rehearsal against a browser-inclusive frame. `ab get box @e2 --json` gives a viewport box, not a screen position. `outerHeight - innerHeight` estimates the top offset only at 1× with DevTools closed or undocked, no bottom browser UI, and negligible window borders. Bottom-docked DevTools contributes its height to that difference; measure the viewport origin from the screen instead.
- Recheck the target and focus after docking, resizing, zooming, layout changes, or switching between the page and browser UI. Confirm the Console prompt rather than clicking output or documentation links. Assert the action's result before continuing. Check that startup hasn't left the address bar selected.
- For keyboard proof, reach focus with actual Tab presses and verify the focused control and outcome. Time key indicators from real events; never display secrets or invent keystrokes. Do not change page styling or inject visual cues into the app.

For a browser-inclusive readiness frame, run this inside the journey with a fresh filename:

```bash
ffmpeg -n -loglevel error -f x11grab -video_size 1600x1000 -i "$DISPLAY" -frames:v 1 "$out/internal/review/browser.png"
```

### Page source and DOM stills

Run the capture helper with a journey like this. The still is the deliverable; keep the short clip in `internal/`.

```bash
prepare() {
  ab open "$target"
  keys Control_L u  # Opens the real view-source tab and selects it.
  sleep 2
  ab tab  # Confirm the view-source tab is the selected one.
  ab check 'input[type=checkbox]'  # Line wrap, because built HTML is often one long line.
  for _ in 1 2 3; do keys Control_L equal; done  # Zoom until the tags are legible.
  keys Control_L f
  sleep 1
  for k in c a n o n i c a l; do keys "$k"; done  # Highlights the first match. Return skips to the next.
  sleep 1
  ffmpeg -n -loglevel error -f x11grab -draw_mouse 0 -video_size 1600x1000 -i "$DISPLAY" -frames:v 1 "$out/internal/originals/01-source.png"
}
perform() { sleep 1; }
```

For the live DOM, stay on the page and use `keys Control_L Shift_L c` to open DevTools Elements, then `keys Control_L f` to search it. To count elements, search by XPath, such as `//h1`, because plain `h1` also matches other text. In both views, check that the highlighted match is the actual tag and not the same word inside embedded JSON.

### Visible readiness and diagnostics

- Give each scene a visible readiness check: the hydrated control works, the expected layout is settled, or the Console result is painted. Use page assertions for page state and a browser-inclusive frame for native UI or Console output; evaluation returning does not establish visible paint.
- For a lazy font used by visible text or an icon, load that element's actual computed font with its displayed text using `document.fonts.load(font, text)`. Confirm the intended glyphs in the frame. `document.fonts.ready` can resolve before a later font request; do not wait for every declared face.
- Start the viewer's reading pause only after the result is visibly rendered. Keep these intentional holds separate from readiness waits; do not use a blanket sleep to stand in for readiness.
- If showing custom diagnostics, make their origin visible in the footage. Prefer visibly executing the actual inspection command in DevTools. If the command is executed off-screen, keep an adjacent caption such as **Manual inspection — agent command, not application logging** visible with its output. Label formatted projections as summaries rather than raw app output. Ordinary UI scenes need no diagnostic labels.
- After navigation, clear or visibly mark old Console output as a prior snapshot before presenting a fresh inspection. Follow the skill's read-only inspection and saved-command rules; do not make an earlier printout appear live.

## Edit and verify

- Keep originals in `internal/clips/` as numbered source clips for revisions, and record the scene map and checks of a multi-scene demo in the internal notes. Save the final to `share/`. Assemble a demo in narrative order at **1600×1000, 20 fps, H.264, yuv420p, MP4**, no audio. Use `-movflags +faststart`. Retain real loading times for continuity claims. Re-record automation mistakes. Don't hide a discrepancy with cuts or speed changes.
- Add captions, highlights and actual key indicators in post. Place them away from controls, errors, focus rings and URLs. Use FFmpeg `drawtext=textfile=...:expansion=none` for literal `%` and half-open intervals like `enable='gte(t,2)*lt(t,5)'` to avoid a one-frame caption overlap. Include title/preceding clip durations when translating event times.
- Run these on the final and verify duration, streams, dimensions and decode. Extract representative frames at actual scene times, not just evenly spaced frames:

```bash
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height,r_frame_rate,pix_fmt -of json "$file"
ffmpeg -v error -xerror -i "$file" -map 0:v:0 -f null -
ffmpeg -n -v error -ss "$time" -i "$file" -frames:v 1 "$out/internal/review/$label.png"
```

Open full-resolution frames from every scene, critical action, caption boundary and final result. Check cursor, address bar, focus, contrast, timing and privacy. Check that rendered results precede reading holds and that the origin of custom diagnostics is visible. Inspect frames around panel-closing transitions; end captions and highlights before their target starts disappearing, not after it has closed. Fix any defect and repeat the checks on the new final. Decoding does not verify what the footage shows.
