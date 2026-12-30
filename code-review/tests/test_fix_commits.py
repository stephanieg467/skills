import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts/fix-commits.sh"


class FixCommitsTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory(prefix="fix-commits-test-")
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.repo = self.root / "work"
        self.repo.mkdir()
        self.settings = {
            "PATH": "/usr/bin:/bin",
            "HOME": str(self.root),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_ALLOW_PROTOCOL": "file",
        }
        self.baseline = self.root / "baseline.txt"
        self.message = self.root / "message.txt"
        self.message.write_text("review fix\n")
        self.git("init", "-q", "-b", "feature")
        self.git("config", "user.name", "Review test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        for name in ("file.txt", "clean.txt", "delete.txt"):
            (self.repo / name).write_text("base\n")
        self.git("add", ".")
        self.git("commit", "-qm", "base")

    def run_command(self, *args, check=True):
        result = subprocess.run(
            args, cwd=self.repo, env=self.settings, text=True,
            capture_output=True, timeout=15,
        )
        if check:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def git(self, *args):
        return self.run_command("git", *args).stdout.strip()

    def script(self, *args, check=True):
        return self.run_command(str(SCRIPT), *map(str, args), check=check)

    def snapshot(self):
        self.script("snapshot", self.baseline)

    def fix(self):
        (self.repo / "clean.txt").write_text(self.git("rev-parse", "HEAD") + "\n")
        self.script("commit", self.baseline, self.message, "clean.txt")

    def bare(self, name, default="main"):
        remote = self.root / name
        self.git("init", "-q", "--bare", "-b", default, str(remote))
        self.git("push", "-q", str(remote), f"HEAD:refs/heads/{default}")
        return remote

    def tip(self, remote, branch):
        return self.git("ls-remote", str(remote), f"refs/heads/{branch}").split("\t")[0]

    def test_only_review_files_commit_and_user_staging_survives(self):
        names = ['a"b', "line\nbreak", "tab\tname", "back\\slash", "é*", "d/n w"]
        for name in names:
            path = self.repo / name
            path.parent.mkdir(exist_ok=True)
            path.write_text("base\n")
        self.git("add", ".")
        self.git("commit", "-qm", "filenames")
        start = self.git("rev-parse", "HEAD")
        for name in ["file.txt", *names]:
            (self.repo / name).write_text("user work\n")
        (self.repo / "user.txt").write_text("staged user work\n")
        self.git("add", "user.txt")
        self.snapshot()

        for path in ["file.txt", "./file.txt", str(self.repo / "file.txt"),
                     *names, "./é*", "d/../d/n w"]:
            result = self.script("commit", self.baseline, self.message, path, check=False)
            self.assertEqual(result.returncode, 3, path)
            self.assertEqual(self.git("rev-parse", "HEAD"), start)
        for name in ["file.txt", *names]:
            self.assertEqual((self.repo / name).read_text(), "user work\n")

        (self.repo / "clean.txt").write_text("fixed\n")
        (self.repo / "new.txt").write_text("new fix\n")
        (self.repo / "delete.txt").unlink()
        self.script("commit", self.baseline, self.message, "clean.txt", "new.txt", "delete.txt")
        self.assertEqual(self.git("show", "HEAD:clean.txt"), "fixed")
        self.assertEqual(self.git("show", "HEAD:new.txt"), "new fix")
        self.assertNotIn("delete.txt", self.git("ls-tree", "--name-only", "HEAD"))
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "user.txt")

        hook = self.repo / ".git/hooks/pre-commit"
        hook.write_text("#!/bin/sh\nexit 1\n")
        hook.chmod(0o755)
        (self.repo / "clean.txt").write_text("unfinished fix\n")
        result = self.script("commit", self.baseline, self.message, "clean.txt", check=False)
        self.assertEqual(result.returncode, 3)
        self.assertEqual((self.repo / "clean.txt").read_text(), "unfinished fix\n")
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "user.txt")

    def test_push_respects_destination_and_publishes_no_earlier_work(self):
        origin = self.bare("origin.git")
        fork = self.bare("fork.git")
        for remote in (origin, fork):
            self.git("push", "-q", str(remote), "HEAD:refs/heads/feature", "HEAD:refs/heads/develop")
        start = self.git("rev-parse", "HEAD")
        self.git("remote", "add", "origin", str(origin))
        self.git("remote", "add", "fork", str(fork))
        self.git("config", "branch.feature.remote", "origin")
        self.git("config", "branch.feature.merge", "refs/heads/develop")
        self.git("config", "remote.pushDefault", "fork")
        self.snapshot()
        self.fix()
        self.script("push", self.baseline)
        self.assertEqual(self.tip(fork, "feature"), self.git("rev-parse", "HEAD"))
        self.assertEqual(self.tip(origin, "feature"), start)
        self.assertEqual(self.tip(origin, "develop"), start)

        self.git("push", "-q", "origin", "HEAD:refs/heads/feature")
        self.git("config", "branch.feature.pushRemote", "origin")
        self.snapshot()
        self.fix()
        self.script("push", self.baseline)
        published = self.git("rev-parse", "HEAD")
        self.assertEqual(self.tip(origin, "feature"), published)
        self.assertEqual(self.tip(origin, "develop"), start)

        fetch = self.bare("fetch.git", default="trunk")
        self.git("switch", "-qc", "main")
        self.git("config", "branch.main.pushRemote", "origin")
        self.git("remote", "set-url", "origin", str(fetch))
        self.git("remote", "set-url", "--push", "origin", str(origin))
        self.snapshot()
        self.fix()
        result = self.script("push", self.baseline, check=False)
        self.assertIn("default branch", result.stderr)
        self.assertEqual(self.tip(origin, "main"), start)
        self.git("remote", "set-url", "--add", "--push", "origin", str(fork))
        result = self.script("push", self.baseline, check=False)
        self.assertIn("several push URLs", result.stderr)
        self.assertEqual(self.tip(fork, "main"), start)

        self.git("switch", "-q", "feature")
        self.git("config", "branch.feature.pushRemote", str(origin))
        self.snapshot()
        self.fix()
        self.script("push", self.baseline)
        published = self.tip(origin, "feature")
        (self.repo / "private.txt").write_text("unpublished user draft\n")
        self.git("add", "private.txt")
        self.git("commit", "-qm", "user draft")
        self.snapshot()
        self.fix()
        result = self.script("push", self.baseline, check=False)
        self.assertEqual(result.returncode, 3)
        self.assertEqual(self.tip(origin, "feature"), published)
        self.snapshot()
        result = self.script("push", self.baseline, check=False)
        self.assertIn("no commits", result.stderr)

        self.git("switch", "-qc", "fresh")
        self.git("config", "branch.fresh.pushRemote", str(origin))
        self.git("config", "branch.fresh.merge", "refs/heads/develop")
        self.snapshot()
        self.fix()
        result = self.script("push", self.baseline, check=False)
        self.assertEqual(result.returncode, 3)
        self.assertEqual(self.tip(origin, "fresh"), "")
        self.assertEqual(self.tip(origin, "develop"), start)

    def test_stalled_signer_is_stopped_without_disabling_signing(self):
        tools = self.root / "bin"
        tools.mkdir()
        deadline = tools / "timeout"
        deadline.write_text('#!/bin/sh\nshift 3\nexec /usr/bin/timeout -k 1 1 "$@"\n')
        deadline.chmod(0o755)
        self.settings["PATH"] = f"{tools}:/usr/bin:/bin"
        signer = tools / "signer"
        pid_file = self.root / "signer.pid"
        signer.write_text(
            "#!/usr/bin/python3\nimport os, pathlib, time\n"
            f"pathlib.Path({str(pid_file)!r}).write_text(str(os.getpid()))\n"
            "time.sleep(60)\n"
        )
        signer.chmod(0o755)
        self.git("config", "commit.gpgsign", "true")
        self.git("config", "gpg.program", str(signer))
        self.snapshot()
        start = self.git("rev-parse", "HEAD")
        (self.repo / "clean.txt").write_text("fix\n")
        result = self.script("commit", self.baseline, self.message, "clean.txt", check=False)
        self.assertEqual(result.returncode, 3)
        self.assertIn("failed or timed out", result.stderr)
        self.assertEqual(self.git("rev-parse", "HEAD"), start)
        self.assertEqual((self.repo / "clean.txt").read_text(), "fix\n")
        self.assertEqual(self.git("config", "commit.gpgsign"), "true")
        self.assertFalse((self.repo / ".git/index.lock").exists())
        with self.assertRaises(ProcessLookupError):
            os.kill(int(pid_file.read_text()), 0)


if __name__ == "__main__":
    unittest.main()
