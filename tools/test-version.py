#!/usr/bin/env python3
"""scripts/version.sh, in a throwaway repository."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent


class VersionTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name)
        # a commit hook's GIT_* would point this at the real repo
        self.env = {**{k: v for k, v in os.environ.items() if not k.startswith("GIT_")},
                    "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
                    "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                    "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
        self.run_("git", "init", "-q", "-b", "main")
        (self.repo / "scripts").mkdir()
        shutil.copy(ROOT / "scripts/version.sh", self.repo / "scripts")
        self.commit("VERSION", "3.01\n")

    def run_(self, *args):
        return subprocess.run(args, cwd=self.repo, env=self.env, check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, name, text):
        path = self.repo / name
        path.parent.mkdir(exist_ok=True)
        path.write_text(text)
        self.run_("git", "add", "-A")
        self.run_("git", "commit", "-qm", name)

    def version(self, *args):
        return self.run_("bash", "scripts/version.sh", *args)

    def test_the_repo_holds_major_and_minor(self):
        self.assertRegex((ROOT / "VERSION").read_text(), re.compile(r"\A\d+\.\d\d\n\Z"))

    def test_fixes_count_themselves_and_docs_do_not(self):
        self.assertEqual(self.version(), "3.01.00")
        self.commit("a.qml", "1")
        self.commit("docs/a.md", "1")
        self.commit("tools/a.py", "1")
        self.assertEqual(self.version(), "3.01.01")
        self.assertEqual(self.version("HEAD~3"), "3.01.00")

    def test_a_bump_starts_the_fixes_again(self):
        self.commit("a.qml", "1")
        self.assertEqual(self.version("minor"), "3.02.00")
        self.commit("b.qml", "1")
        self.assertEqual(self.version(), "3.02.00")
        self.assertEqual(self.version("major"), "4.00.00")
        self.commit("c.qml", "1")
        self.commit("d.qml", "1")
        self.assertEqual(self.version(), "4.00.01")

    def test_a_hundred_fixes_carry_and_the_next_bump_is_higher(self):
        self.commit("VERSION", "3.99\n")
        for i in range(101):
            self.commit("a", str(i))
        self.assertEqual(self.version(), "4.00.01")
        self.assertEqual(self.version("minor"), "4.01.00")


if __name__ == "__main__":
    unittest.main()
