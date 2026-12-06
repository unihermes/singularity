#!/usr/bin/env python3
"""update.sh's pull, against throwaway clones with the applying steps stubbed."""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = "one\ntwo\nthree\nfour\nfive\nsix\nseven\n"


class UpdatePull(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        # a commit hook's GIT_* would point these clones at the real repo
        inherited = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env = {**inherited, "HOME": tmp.name, "TMPDIR": tmp.name,
                    "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
                    "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                    "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid",
                    "PATH": f"{tmp.name}/bin:{os.environ['PATH']}"}
        self.script("bin/pacman", "#!/bin/sh\n")

        self.other = self.tmp / "other"
        self.git(self.tmp, "init", "-q", "-b", "main", str(self.other))
        (self.other / "scripts").mkdir()
        shutil.copy(ROOT / "update.sh", self.other)
        shutil.copy(ROOT / "scripts/lib.sh", self.other / "scripts")
        self.script("other/link.sh", "#!/bin/sh\n")
        (self.other / "scripts/hardware.sh").write_text(
            "select_machine() { machine=test; }\nenable_multilib() { :; }\nenable_cachyos() { :; }\n"
            "machine_lists() { :; }\nsplit_repo_aur() { repo_pkgs=(); aur_pkgs=(); }\n")
        (self.other / "packages").mkdir()
        for name in ("pacman", "aur"):
            (self.other / f"packages/{name}.txt").write_text("")
        self.commit(self.other, "file", BASE)

        self.clone = self.tmp / "clone"
        self.git(self.tmp, "clone", "-q", str(self.other), str(self.clone))

    def script(self, name, text):
        path = self.tmp / name
        path.parent.mkdir(exist_ok=True)
        path.write_text(text)
        path.chmod(0o755)

    def git(self, repo, *args):
        return subprocess.run(["git", "-C", str(repo), *args], env=self.env, check=True,
                              capture_output=True, text=True).stdout

    def commit(self, repo, name, text):
        (repo / name).write_text(text)
        self.git(repo, "add", "-A")
        self.git(repo, "commit", "-qm", f"change {name}")

    def update(self):
        return subprocess.run(["./update.sh"], cwd=self.clone, env=self.env,
                              capture_output=True, text=True)

    def state(self):
        return (self.git(self.clone, "rev-parse", "HEAD"),
                self.git(self.clone, "status", "--porcelain"),
                (self.clone / "file").read_text())

    def assert_settled(self):
        self.assertEqual(self.git(self.clone, "stash", "list"), "")
        self.assertEqual(self.git(self.clone, "worktree", "list").count("\n"), 1)

    def test_keeps_local_commits_and_uncommitted_changes(self):
        self.commit(self.other, "file", BASE.replace("one", "ONE"))
        self.commit(self.clone, "local", "mine\n")
        (self.clone / "file").write_text(BASE.replace("seven", "SEVEN"))
        (self.clone / "untracked").write_text("new\n")
        result = self.update()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.clone / "file").read_text(),
                         BASE.replace("one", "ONE").replace("seven", "SEVEN"))
        self.assertEqual(self.git(self.clone, "rev-list", "--count", "@{u}..HEAD"), "1\n")
        self.assertEqual(self.git(self.clone, "rev-list", "--count", "HEAD..@{u}"), "0\n")
        self.assertTrue((self.clone / "untracked").exists())
        self.assert_settled()

    def assert_refused(self, message):
        before = self.state()
        result = self.update()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(message, result.stderr)
        self.assertEqual(self.state(), before)
        self.assert_settled()

    def test_conflicting_commit_changes_nothing(self):
        self.commit(self.other, "file", BASE.replace("one", "theirs"))
        self.commit(self.clone, "file", BASE.replace("one", "mine"))
        self.assert_refused("local commits conflict")

    def test_conflicting_uncommitted_change_changes_nothing(self):
        self.commit(self.other, "file", BASE.replace("one", "theirs"))
        (self.clone / "file").write_text(BASE.replace("one", "mine"))
        self.assert_refused("uncommitted changes conflict")

    def test_untracked_file_in_the_way_changes_nothing(self):
        self.commit(self.other, "added", "theirs\n")
        (self.clone / "added").write_text("mine\n")
        (self.clone / "file").write_text(BASE.replace("seven", "SEVEN"))
        self.assert_refused("couldn't pull")
        self.assertEqual((self.clone / "added").read_text(), "mine\n")


if __name__ == "__main__":
    unittest.main()
