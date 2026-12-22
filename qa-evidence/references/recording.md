# Recording a browser demo on WSL or Linux

Default: a silent, concise MP4 with deliberate pauses, a short title and closing for multi-scene demos, readable white captions on dark bands, and only the highlights needed to follow the change. Let the story dictate the length. Keep the address bar, cursor and controls readable. Use the requested visual reference when supplied.

## Capture

1. Check for Bash, `agent-browser`, headed Chromium, `xvfb-run`, Xvfb, xauth, FFmpeg with x11grab/libx264 and FFprobe. Native pointer input uses Python 3, libX11 and libXtst. The helper finds Playwright's cached Linux Chromium; set `QA_CHROME` to another verified headed Chromium binary if needed. Do not install dependencies or disable the sandbox to get a take.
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
mkdir -p "$out/clips" "$out/review"
target="$url" bash "$skill/scripts/capture.sh" "$out/clips/01-delivery.mp4" "$scratch_dir/journey.sh"
```

`$skill` is the absolute directory containing `qa-evidence/SKILL.md`. The helper refuses existing outputs and decodes each completed take. A failed run can leave a partial clip; keep it out of the final. Use a new filename for retakes.

- For a visible mouse, use `pointer X Y` to move, `pointer X Y click` to move and click on the private display. CDP clicks alone can leave the recorded OS cursor stationary. Measure **screen** coordinates in rehearsal: `ab get box @e2 --json` gives a viewport box; add the browser offset (`ab eval 'outerHeight - innerHeight'` for the top bar at 1×). Confirm the target, then assert the result. Don't reuse coordinates after layout changes. For a browser-inclusive still use `ffmpeg -n -loglevel error -f x11grab -video_size 1600x1000 -i "$DISPLAY" -frames:v 1 "$out/browser.png"` inside the journey.
- For keyboard proof, reach focus with actual Tab presses. Verify the focused control and outcome. Time key indicators from the real events; never display secrets or invent keystrokes. Check that browser startup hasn't left the address bar selected. Do not change page styling or inject visual cues into the app.

## Edit and verify

- Keep originals in `clips/`. Assemble in narrative order at **1600×1000, 20 fps, H.264, yuv420p, MP4**, no audio. Use `-movflags +faststart`. Retain real loading times for continuity claims. Re-record automation mistakes. Don't hide a discrepancy with cuts or speed changes.
- Add captions, highlights and actual key indicators in post. Place them away from controls, errors, focus rings and URLs. Use FFmpeg `drawtext=textfile=...:expansion=none` for literal `%` and half-open intervals like `enable='gte(t,2)*lt(t,5)'` to avoid a one-frame caption overlap. Include title/preceding clip durations when translating event times.
- Run these on the final and verify duration, streams, dimensions and decode. Extract representative frames at actual scene times, not just evenly spaced frames:

```bash
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height,r_frame_rate,pix_fmt -of json "$file"
ffmpeg -v error -xerror -i "$file" -map 0:v:0 -f null -
ffmpeg -n -v error -ss "$time" -i "$file" -frames:v 1 "$out/review/$label.png"
```

Open full-resolution frames from every scene, critical action, caption boundary and final result. Check cursor, address bar, focus, contrast, timing and privacy. Fix any defect and repeat the checks on the new final. Decoding does not verify what the footage shows.
