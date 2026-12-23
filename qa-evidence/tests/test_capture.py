import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import textwrap
import unittest


CAPTURE = Path(__file__).resolve().parents[1] / "scripts/capture.sh"


def running(pid):
    stat = Path(f"/proc/{pid}/stat")
    return stat.exists() and stat.read_text().split(") ")[1][0] != "Z"


class CaptureLifecycleTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.clip = self.root / "take.mp4"
        self.journey = self.root / "journey.sh"
        self.journey.write_text("prepare() { :; }\nperform() { :; }\n")
        self.sentinel = subprocess.Popen(["sleep", "60"])
        self.addCleanup(self.clean_up)
        self.script("xvfb-run", "#!/bin/bash\nshift 3\nexec \"$@\"\n")
        self.script("agent-browser", "#!/bin/bash\nexit 0\n")
        self.script("chrome", f'''#!/usr/bin/python3
import os
from pathlib import Path
import signal
import subprocess
import sys
import time
root = Path({str(self.root)!r})
if sys.argv[-1] == 'writer':
    (root / 'writer.pid').write_text(str(os.getpid()))
    mode = (root / 'mode').read_text()
    signal.signal(signal.SIGTERM, signal.SIG_IGN if mode == 'stubborn-writer' else lambda *_: sys.exit(0))
    while True:
        time.sleep(.05)
(root / 'browser.pid').write_text(str(os.getpid()))
profile = Path(next(a.split('=', 1)[1] for a in sys.argv if a.startswith('--user-data-dir=')))
profile.mkdir()
(root / 'scratch').write_text(str(profile.parent))
subprocess.Popen([sys.executable, __file__, 'writer'])
while not (root / 'writer.pid').exists():
    time.sleep(.01)
(profile / 'DevToolsActivePort').write_text('12345\\n')
while True:
    time.sleep(.05)
''')
        self.script("ffmpeg", f'''#!/usr/bin/python3
from pathlib import Path
import sys
root = Path({str(self.root)!r})
mode = (root / 'mode').read_text()
if '-progress' not in sys.argv:
    sys.exit(8 if mode == 'decode-fail' else 0)
Path(sys.argv[-1]).write_text('test clip')
Path(sys.argv[sys.argv.index('-progress') + 1]).write_text('frame=1\\n')
sys.stdin.read(1)
sys.exit(7 if mode == 'encode-fail' else 0)
''')
        self.script("rm", f'''#!/usr/bin/python3
from pathlib import Path
import subprocess
import sys
root = Path({str(self.root)!r})
mode = (root / 'mode').read_text()
pid_file = root / 'writer.pid'
if pid_file.exists():
    stat = Path('/proc/' + pid_file.read_text() + '/stat')
    if stat.exists() and stat.read_text().split(') ')[1][0] != 'Z':
        sys.exit('Directory not empty: capture profile writer still active')
if mode == 'cleanup-fail':
    sys.exit('simulated profile removal failure')
sys.exit(subprocess.call(['/usr/bin/rm', *sys.argv[1:]]))
''')

    def script(self, name, source):
        path = self.bin / name
        path.write_text(textwrap.dedent(source))
        path.chmod(0o700)

    def clean_up(self):
        for name in ("browser", "writer"):
            path = self.root / f"{name}.pid"
            if path.exists() and running(int(path.read_text())):
                os.kill(int(path.read_text()), 9)
        self.sentinel.terminate()
        self.sentinel.wait()
        scratch = self.root / "scratch"
        if scratch.exists():
            shutil.rmtree(scratch.read_text(), ignore_errors=True)
        shutil.rmtree(self.root)

    def capture(self, mode="normal"):
        (self.root / "mode").write_text(mode)
        return subprocess.run(
            ["bash", "-c", 'PATH="$1:$PATH" QA_CHROME="$1/chrome" bash "$2" "$3" "$4"',
             "test", str(self.bin), str(CAPTURE), str(self.clip), str(self.journey)],
            capture_output=True, text=True, timeout=20,
        )

    def assert_stopped(self):
        for name in ("browser", "writer"):
            self.assertFalse(running(int((self.root / f"{name}.pid").read_text())), name)
        self.assertIsNone(self.sentinel.poll(), "unrelated process was stopped")

    def test_waits_for_profile_writers_before_removal(self):
        result = self.capture()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_stopped()
        self.assertTrue(self.clip.exists())
        self.assertFalse(Path((self.root / "scratch").read_text()).exists())

    def test_action_failure_keeps_status_and_diagnostics(self):
        self.journey.write_text("prepare() { :; }\nperform() { echo 'action failed' >&2; exit 42; }\n")
        result = self.capture()
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertIn("action failed", result.stderr)
        self.assert_stopped()
        scratch = Path((self.root / "scratch").read_text())
        self.assertTrue((scratch / "browser.log").exists())
        self.assertFalse((scratch / "profile").exists())
        self.assertIn(str(scratch), result.stderr)

    def test_encoding_failure_keeps_status(self):
        result = self.capture("encode-fail")
        self.assertEqual(result.returncode, 7, result.stderr)
        self.assert_stopped()

    def test_decoding_failure_keeps_status(self):
        result = self.capture("decode-fail")
        self.assertEqual(result.returncode, 8, result.stderr)
        self.assert_stopped()

    def test_cleanup_failure_distinguishes_valid_clip_and_retains_scratch(self):
        result = self.capture("cleanup-fail")
        self.assertEqual(result.returncode, 3, result.stderr)
        self.assert_stopped()
        self.assertIn("decoded successfully", result.stdout)
        self.assertIn("Cleanup failed", result.stderr)
        self.assertIn(str(self.clip), result.stderr)
        self.assertIn((self.root / "scratch").read_text(), result.stderr)
        self.assertTrue(self.clip.exists())

    def test_cleanup_failure_does_not_mask_action_failure(self):
        self.journey.write_text("prepare() { :; }\nperform() { exit 42; }\n")
        result = self.capture("cleanup-fail")
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertIn("Cleanup failed", result.stderr)
        self.assert_stopped()

    def test_escalates_only_the_capture_group_for_a_stubborn_writer(self):
        result = self.capture("stubborn-writer")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_stopped()
        self.assertFalse(Path((self.root / "scratch").read_text()).exists())

    def test_signal_keeps_failure_status_and_stops_writers(self):
        self.journey.write_text("prepare() { :; }\nperform() { kill -TERM $$; }\n")
        result = self.capture()
        self.assertEqual(result.returncode, 130, result.stderr)
        self.assert_stopped()

    def test_unresponsive_close_is_bounded(self):
        self.script("agent-browser", '#!/bin/bash\nif [[ $3 == close ]]; then sleep 60; fi\n')
        result = self.capture()
        self.assertEqual(result.returncode, 3, result.stderr)
        self.assert_stopped()
        self.assertIn("close", result.stderr)


if __name__ == "__main__":
    unittest.main()
