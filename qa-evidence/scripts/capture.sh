#!/usr/bin/env bash
set -euo pipefail
umask 077
if [[ $# != 2 || $1 != *.mp4 || -e $1 || -L $1 || ! -r $2 ]]; then
  echo 'Usage: capture.sh NEW-CLIP.mp4 JOURNEY.sh (defines prepare and perform)' >&2
  exit 2
fi

# Keep the display alive for the entire take, not just the first browser command.
exec xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' bash -euo pipefail -s -- "$@" <<'CAPTURE'
clip=$(realpath -- "$1")
journey=$(realpath -- "$2")
chrome=${QA_CHROME:-}
if [[ -z $chrome ]]; then
  chrome=$(printf '%s\n' "$HOME"/.cache/ms-playwright/chromium-*/chrome-linux64/chrome | sort -V | tail -1)
fi
[[ -x $chrome ]] || { echo 'Set QA_CHROME to a headed Chromium executable.' >&2; exit 1; }

unset encoder connected browser
scratch=$(mktemp -d)
session="qa-${scratch##*/}"
readonly scratch session clip journey
ab() { agent-browser --session "$session" "$@"; }

# CDP clicks don't move the X11 cursor that x11grab records.
pointer() {
  python3 - "$@" <<'PY'
import ctypes as c
import sys
import time

x, y = map(int, sys.argv[1:3])
if not (0 <= x < 1600 and 0 <= y < 1000) or sys.argv[3:] not in ([], ['click']):
    sys.exit('Usage: pointer X Y [click] within the private 1600x1000 display')
x11 = c.CDLL('libX11.so.6')
xt = c.CDLL('libXtst.so.6')
x11.XOpenDisplay.restype = c.c_void_p
display = c.c_void_p(x11.XOpenDisplay(None))
if not display:
    sys.exit('Cannot open the private display')
xt.XTestFakeMotionEvent(display, -1, x, y, 0)
x11.XSync(display, 0)
if sys.argv[3:]:
    time.sleep(0.35)
    xt.XTestFakeButtonEvent(display, 1, 1, 0)
    xt.XTestFakeButtonEvent(display, 1, 0, 0)
x11.XCloseDisplay(display)
PY
}

cleanup() {
  if [[ -n ${encoder:-} ]]; then printf q >&3; wait "$encoder" || true; fi
  if [[ -n ${connected:-} ]]; then ab close </dev/null >/dev/null || true; fi
  if [[ -n ${browser:-} ]]; then kill "$browser" 2>/dev/null || true; wait "$browser" || true; fi
  rm -r -- "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

"$chrome" --ozone-platform=x11 --no-first-run --no-default-browser-check --disable-infobars \
  --disable-background-networking --disable-sync --window-position=0,0 --window-size=1600,1000 \
  --user-data-dir="$scratch/profile" --remote-debugging-port=0 about:blank \
  </dev/null >"$scratch/browser.log" 2>&1 &
browser=$!
port_file="$scratch/profile/DevToolsActivePort"
for _ in {1..150}; do
  [[ -s $port_file ]] && break
  kill -0 "$browser" 2>/dev/null || break
  sleep .1
done
[[ -s $port_file ]] || { head -5 "$scratch/browser.log" >&2; exit 1; }
connected=1
ab connect "$(head -1 "$port_file")" </dev/null
source "$journey" </dev/null
prepare </dev/null

mkfifo "$scratch/control"
exec 3<>"$scratch/control"
ffmpeg -n -loglevel error -progress "$scratch/progress" -f x11grab -draw_mouse 1 \
  -video_size 1600x1000 -framerate 20 -i "$DISPLAY" -an -c:v libx264 \
  -preset veryfast -crf 18 -pix_fmt yuv420p -movflags +faststart "$clip" <&3 &
encoder=$!
for _ in {1..100}; do
  [[ -s $scratch/progress ]] && break
  kill -0 "$encoder" 2>/dev/null || break
  sleep .1
done
[[ -s $scratch/progress ]] || { echo 'No frames recorded.' >&2; exit 1; }
perform </dev/null
printf q >&3
wait "$encoder"
unset encoder
ffmpeg -v error -xerror -i "$clip" -map 0:v:0 -f null - </dev/null
CAPTURE
