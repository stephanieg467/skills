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

# XTest reaches browser chrome and moves the cursor that x11grab records; CDP doesn't.
native_input() {
  python3 - "$@" <<'PY'
import ctypes as c
import sys
import time

kind, *args = sys.argv[1:]
if kind == 'pointer':
    if len(args) not in (2, 3) or args[2:] not in ([], ['click'], ['down'], ['up']):
        sys.exit('Usage: pointer X Y [click|down|up]')
    x, y = map(int, args[:2])
    if not (0 <= x < 1600 and 0 <= y < 1000):
        sys.exit('Pointer must be within the private 1600x1000 display')
elif kind != 'keys' or not args:
    sys.exit('Usage: keys KEYSYM [KEYSYM ...] (one chord, e.g. Control_L l)')
x11 = c.CDLL('libX11.so.6')
xt = c.CDLL('libXtst.so.6')
x11.XOpenDisplay.restype = c.c_void_p
x11.XStringToKeysym.restype = c.c_ulong
x11.XKeysymToKeycode.restype = c.c_ubyte
display = c.c_void_p(x11.XOpenDisplay(None))
if not display:
    sys.exit('Cannot open the private display')
try:
    if kind == 'pointer':
        xt.XTestFakeMotionEvent(display, -1, x, y, 0)
        x11.XSync(display, 0)
        if args[2:] == ['click']:
            time.sleep(0.35)
        if args[2:] in (['click'], ['down']):
            xt.XTestFakeButtonEvent(display, 1, 1, 0)
        if args[2:] in (['click'], ['up']):
            xt.XTestFakeButtonEvent(display, 1, 0, 0)
    else:
        codes = [x11.XKeysymToKeycode(display, c.c_ulong(x11.XStringToKeysym(k.encode()))) for k in args]
        if not all(codes):
            sys.exit('Unknown or unmapped X keysym in: ' + ' '.join(args))
        for code in codes:
            xt.XTestFakeKeyEvent(display, code, 1, 0)
        for code in reversed(codes):
            xt.XTestFakeKeyEvent(display, code, 0, 0)
    x11.XSync(display, 0)
finally:
    x11.XCloseDisplay(display)
PY
}
pointer() { native_input pointer "$@"; }
keys() { native_input keys "$@"; }

# Orphaned zombies cannot write profiles, but may await reaping outside this shell.
group_running() {
  ps -eo pgid=,stat= | awk -v group="$1" '$1 == group && $2 !~ /^Z/ { live=1 } END { exit !live }'
}
stop_group() {
  local pid=$1
  kill -TERM -- "-$pid" 2>/dev/null || true
  # Allow five seconds for profile writes, then one second after forced shutdown.
  for _ in {1..50}; do group_running "$pid" || return 0; sleep .1; done
  kill -KILL -- "-$pid" 2>/dev/null || true
  for _ in {1..10}; do group_running "$pid" || return 0; sleep .1; done
  ! group_running "$pid"
}
finish_encoder() {
  local status=0
  printf q >&3
  # A local MP4 trailer should flush within ten seconds.
  for _ in {1..100}; do kill -0 "$encoder" 2>/dev/null || break; sleep .1; done
  if kill -0 "$encoder" 2>/dev/null; then
    echo 'Encoder finalization timed out.' >&2
    if ! stop_group "$encoder"; then
      echo "Encoder group $encoder could not be stopped; retain scratch: $scratch" >&2
      unset encoder
      return 1
    fi
    status=1
  fi
  wait "$encoder" || status=$?
  unset encoder
  return "$status"
}
cleanup() {
  local status=$? failed=0 browser_stopped=1
  trap - EXIT
  trap '' INT TERM HUP
  set +e
  if [[ -n ${encoder:-} ]]; then finish_encoder || failed=1; fi
  if [[ -n ${connected:-} ]]; then
    if ! timeout -k 1s 5s agent-browser --session "$session" close </dev/null >"$scratch/close.log" 2>&1; then
      echo "Session close failed or timed out; using capture-owned process shutdown. See $scratch/close.log" >&2
      failed=1
    fi
  fi
  if [[ -n ${browser:-} ]]; then
    stop_group "$browser" || {
      echo "Browser group $browser could not be stopped; retaining its profile." >&2
      failed=1; browser_stopped=0
    }
    if (( browser_stopped )); then wait "$browser" 2>/dev/null; fi
  fi
  if (( browser_stopped )); then
    if (( status == 0 && failed == 0 )); then
      rm -r -- "$scratch" || failed=1
    elif [[ -d $scratch/profile ]]; then
      rm -r -- "$scratch/profile" || failed=1
    fi
  fi
  if (( failed )); then
    echo "Cleanup failed (capture status $status). Clip retained if created: $clip; inspect scratch: $scratch" >&2
  elif (( status != 0 )); then
    echo "Capture failed (status $status). Diagnostics: $scratch; clip may be partial: $clip" >&2
  fi
  if (( status == 0 && failed )); then status=3; fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

# Each group contains only this invocation's browser or encoder and its children.
setsid "$chrome" --ozone-platform=x11 --no-first-run --no-default-browser-check --disable-infobars \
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
setsid ffmpeg -n -loglevel error -progress "$scratch/progress" -f x11grab -draw_mouse 1 \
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
finish_encoder
ffmpeg -v error -xerror -i "$clip" -map 0:v:0 -f null - </dev/null
echo "Capture decoded successfully: $clip"
CAPTURE
