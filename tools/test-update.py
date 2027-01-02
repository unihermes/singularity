#!/usr/bin/env python3
"""update.sh's pull, against throwaway clones with the applying steps stubbed."""

import os
import shutil
import subprocess
import tempfile
import time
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
        for name in ("lib.sh", "pending.sh"):
            shutil.copy(ROOT / "scripts" / name, self.other / "scripts")
        self.script("other/link.sh", "#!/bin/sh\n")
        (self.other / "scripts/hardware.sh").write_text(
            "select_machine() { machine=test; }\nenable_repos() { :; }\ncollect_packages() { repo_pkgs=(); aur_pkgs=(); }\n")
        (self.other / "packages").mkdir()
        for name in ("pacman", "aur"):
            (self.other / f"packages/{name}.txt").write_text("")
        self.commit(self.other, "file", BASE)

        self.clone = self.tmp / "clone"
        self.git(self.tmp, "clone", "-q", str(self.other), str(self.clone))
        self.git(self.clone, "config", "singularity.autoCommit", "false")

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

    def test_says_when_the_sidebar_is_out_of_date(self):
        self.script("bin/pgrep", f"#!/bin/sh\necho {os.getpid()}\n")
        qs = self.clone / "dotfiles/quickshell/.config/quickshell"
        for name in ("AiHost.qml", "sidebar/A.qml", "services/ai/Ai.qml", "services/Session.qml", "scripts/ai.py", "scripts/antigravity.py"):
            (qs / name).parent.mkdir(parents=True, exist_ok=True)
            (qs / name).write_text("")
            os.utime(qs / name, (1, 1))

        def told():
            result = subprocess.run(["scripts/pending.sh"], cwd=self.clone, env=self.env,
                                    check=True, capture_output=True, text=True)
            self.assertEqual(result.stderr, "")
            return "sidebar\t" in result.stdout

        later = time.time() + 1000
        os.utime(qs / "services/Session.qml", (later, later))
        self.assertFalse(told())
        os.utime(qs / "services/ai/Ai.qml", (later, later))
        self.assertTrue(told())

    def test_says_when_the_installer_has_to_run(self):
        def record(*mode):
            subprocess.run(["scripts/pending.sh", "--record", *mode], cwd=self.clone, env=self.env, check=True)

        def after(name, text):
            (self.other / name).parent.mkdir(parents=True, exist_ok=True)
            self.commit(self.other, name, text)
            result = self.update()
            self.assertEqual(result.returncode, 0, result.stderr)
            return [line for line in result.stderr.splitlines() if "install.sh" in line]

        # not in / on any machine, so only the record tells what's new
        conf = "system/etc/singularity-test/a.conf"
        packages, services = "scripts/install/packages.sh", "scripts/install/services.sh"
        self.assertIn("run ./install.sh --setup once", after(conf, "1\n")[0])
        after(packages, "one\n")
        after(services, "one\n")
        record()
        self.assertEqual(after("other", "1\n"), [])
        self.assertEqual(after(conf, "2\n"), [])           # one this machine does without
        self.assertEqual(after(services, "# why\n\none\n"), [])
        self.assertIn("run ./install.sh --setup: the update changed services.sh", after(services, "two\n")[0])
        record("setup")
        self.assertEqual(after("other", "2\n"), [])
        self.assertIn("--setup: the update changed b.conf", after(conf.replace("a.", "b."), "1\n")[0])
        self.assertIn("run ./install.sh: the update changed b.conf, packages.sh", after(packages, "two\n")[0])
        record("setup")                                     # setup doesn't do packages
        self.assertIn("run ./install.sh: the update changed packages.sh", after("other", "3\n")[0])
        record()
        self.assertEqual(after("other", "4\n"), [])

    def test_pushes_commits_that_are_ahead(self):
        self.git(self.other, "config", "receive.denyCurrentBranch", "updateInstead")
        self.commit(self.other, "file", BASE.replace("one", "ONE"))
        self.commit(self.clone, "local", "mine\n")
        result = self.update()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.git(self.other, "rev-parse", "HEAD"), self.git(self.clone, "rev-parse", "HEAD"))
        self.assertEqual((self.other / "local").read_text(), "mine\n")

    def test_a_failed_push_warns_and_keeps_the_commit(self):
        self.commit(self.clone, "local", "mine\n")
        result = self.update()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("couldn't push", result.stderr)
        self.assertEqual(self.git(self.clone, "rev-list", "--count", "@{u}..HEAD"), "1\n")

    def test_autopush_can_be_turned_off(self):
        self.git(self.other, "config", "receive.denyCurrentBranch", "updateInstead")
        self.git(self.clone, "config", "singularity.autoPush", "false")
        self.commit(self.clone, "local", "mine\n")
        result = self.update()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.other / "local").exists())

    def test_commits_local_edits_rebases_and_pushes_them(self):
        self.git(self.clone, "config", "singularity.autoCommit", "true")
        self.git(self.other, "config", "receive.denyCurrentBranch", "updateInstead")
        self.commit(self.other, "file", BASE.replace("one", "ONE"))
        (self.clone / "file").write_text(BASE.replace("seven", "SEVEN"))
        (self.clone / "untracked").write_text("new\n")
        result = self.update()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.git(self.clone, "status", "--porcelain"), "?? untracked\n")
        merged = BASE.replace("one", "ONE").replace("seven", "SEVEN")
        self.assertEqual((self.clone / "file").read_text(), merged)
        self.assertEqual(self.git(self.other, "rev-parse", "HEAD"), self.git(self.clone, "rev-parse", "HEAD"))
        self.assertEqual((self.other / "file").read_text(), merged)
        self.assert_settled()

    def test_conflicting_local_edits_are_committed_but_not_merged(self):
        self.git(self.clone, "config", "singularity.autoCommit", "true")
        self.commit(self.other, "file", BASE.replace("one", "theirs"))
        (self.clone / "file").write_text(BASE.replace("one", "mine"))
        result = self.update()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("local commits conflict", result.stderr)
        self.assertEqual(self.git(self.clone, "status", "--porcelain"), "")
        self.assertEqual((self.clone / "file").read_text(), BASE.replace("one", "mine"))
        self.assertEqual(self.git(self.clone, "rev-list", "--count", "@{u}..HEAD"), "1\n")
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


class SubmoduleSync(unittest.TestCase):
    """lib.sh's sync_submodules, against a throwaway superproject and submodule."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        inherited = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env = {**inherited, "HOME": tmp.name, "GIT_CONFIG_GLOBAL": os.devnull,
                    "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_COUNT": "1",
                    "GIT_CONFIG_KEY_0": "protocol.file.allow", "GIT_CONFIG_VALUE_0": "always",
                    "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                    "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
        self.sub = self.tmp / "sub"
        self.git(self.tmp, "init", "-q", "-b", "main", str(self.sub))
        self.commit(self.sub, "css", "v1\n")
        self.top = self.tmp / "top"
        self.git(self.tmp, "init", "-q", "-b", "main", str(self.top))
        self.git(self.top, "submodule", "add", "-q", str(self.sub), "css-dir")
        self.git(self.top, "commit", "-qm", "add submodule")
        self.clone = self.tmp / "clone"

    def git(self, repo, *args):
        return subprocess.run(["git", "-C", str(repo), *args], env=self.env, check=True,
                              capture_output=True, text=True).stdout

    def commit(self, repo, name, text):
        (repo / name).write_text(text)
        self.git(repo, "add", "-A")
        self.git(repo, "commit", "-qm", f"change {name}")

    def advance(self):
        """The submodule gets a commit upstream and the superproject records it."""
        self.commit(self.sub, "css", "v2\n")
        self.git(self.top / "css-dir", "pull", "-q", "origin", "main")
        self.git(self.top, "add", "css-dir")
        self.git(self.top, "commit", "-qm", "bump")

    def sync(self):
        script = f"source {ROOT}/scripts/lib.sh; sync_submodules"
        return subprocess.run(["bash", "-c", script], cwd=self.clone, env=self.env,
                              capture_output=True, text=True)

    def plain_clone(self):
        self.git(self.tmp, "clone", "-q", str(self.top), str(self.clone))

    def test_fetches_a_missing_submodule(self):
        self.plain_clone()
        self.assertFalse((self.clone / "css-dir/css").exists())
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.clone / "css-dir/css").read_text(), "v1\n")

    def test_moves_a_lagging_submodule_up_and_stays_on_its_branch(self):
        self.plain_clone()
        self.sync()
        self.git(self.clone / "css-dir", "checkout", "-q", "-B", "main")
        self.advance()
        self.git(self.clone, "pull", "-q")
        self.assertEqual((self.clone / "css-dir/css").read_text(), "v1\n")
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.clone / "css-dir/css").read_text(), "v2\n")
        self.assertEqual(self.git(self.clone / "css-dir", "branch", "--show-current"), "main\n")

    def test_leaves_local_commits_and_changes_alone(self):
        self.plain_clone()
        self.sync()
        self.git(self.clone / "css-dir", "checkout", "-q", "-B", "main")
        self.advance()
        self.git(self.clone, "pull", "-q")
        mine = self.clone / "css-dir"
        self.commit(mine, "local", "mine\n")
        head = self.git(mine, "rev-parse", "HEAD")
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("not in this checkout's record", result.stderr)
        self.assertEqual(self.git(mine, "rev-parse", "HEAD"), head)
        self.git(mine, "reset", "-q", "--hard", "HEAD~1")
        (mine / "css").write_text("dirty\n")
        result = self.sync()
        self.assertIn("uncommitted changes", result.stderr)
        self.assertEqual((mine / "css").read_text(), "dirty\n")


if __name__ == "__main__":
    unittest.main()
