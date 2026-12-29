#!/usr/bin/env python3
"""Regression checks for compact discovery and check selection."""
import contextlib
import importlib.util
import io
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent


class ContextTests(unittest.TestCase):
    def run_context(self, *args):
        return subprocess.run([sys.executable, str(ROOT / "tools/context.py"), *args],
                              cwd="/tmp", capture_output=True, text=True)

    def test_filtered_outline(self):
        result = self.run_context("qs/services/Settings.qml", "--match", "function", "--limit", "2")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("function setDensity", result.stdout)
        self.assertNotIn("property alias", result.stdout)
        self.assertIn("more;", result.stdout)

    def test_markdown_headings(self):
        result = self.run_context("docs/design/elements.md", "--match", "controls")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("## Controls", result.stdout)
        self.assertNotIn("## Chevrons", result.stdout)

    def test_inventory_filter(self):
        result = self.run_context("qs", "--match", "SERVICES")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("services/:", result.stdout)
        self.assertNotIn("settings/:", result.stdout)

    def test_largest_files(self):
        result = self.run_context("qs/services", "--largest", "--match", r"\.qml:", "--limit", "3")
        self.assertEqual(result.returncode, 0, result.stderr)
        rows = result.stdout.splitlines()[1:4]
        sizes = [int(row.rsplit(": ", 1)[1].split()[0]) for row in rows]
        self.assertEqual(len(sizes), 3)
        self.assertEqual(sizes, sorted(sizes, reverse=True))
        self.assertTrue(all(".qml:" in row for row in rows))

    def test_invalid_arguments(self):
        for args in [("/tmp",), ("--limit", "0"), ("--match", "["), ("missing-directory",),
                     ("missing-directory", "--largest")]:
            with self.subTest(args=args):
                result = self.run_context(*args)
                self.assertEqual(result.returncode, 2)
                self.assertNotIn("Traceback", result.stderr)


class UnusedTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        spec = importlib.util.spec_from_file_location('check_unused', ROOT / 'tools/check-unused.py')
        cls.checker = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.checker)

    def test_duplicate_declarations_are_not_reads(self):
        body = 'Item {\n    function disarmNow() {}\n    property bool obsolete: false\n    signal forgotten()\n}'
        found = self.checker.find_unused({'shell.qml': 'A {}\nB {}', 'A.qml': body, 'B.qml': body})
        self.assertEqual({(f, n) for f, n, _ in found},
                         {(f, n) for f in ('A.qml', 'B.qml') for n in ('disarmNow', 'obsolete', 'forgotten')})

    def test_calls_bindings_handlers_and_inheritance_count(self):
        sources = {
            'shell.qml': 'Child {}',
            'Base.qml': 'Item {\n    function helper() {}\n    property bool ready: true\n    signal changed()\n}',
            'Child.qml': 'Base {\n    function onCompleted() { helper() }\n    visible: ready\n    onChanged: {}\n}',
        }
        self.assertEqual(self.checker.find_unused(sources), [])

    def test_external_entry_points_keep_their_allowance(self):
        self.assertEqual(self.checker.find_unused({'shell.qml': 'function saveDefault() {}'}), [])


class SyntaxTests(unittest.TestCase):
    def test_extensionless_helpers_and_python(self):
        with tempfile.TemporaryDirectory() as directory:
            for name, source in [('helper', '#!/bin/sh\nif then\n'),
                                 ('python-helper', '#!/usr/bin/env python3\ndef broken(\n'),
                                 ('module.py', 'def broken(\n')]:
                with self.subTest(name=name):
                    file = Path(directory) / name
                    file.write_text(source)
                    result = subprocess.run([sys.executable, str(ROOT / 'tools/check-syntax.py'), str(file)],
                                            capture_output=True, text=True)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(str(file), result.stdout + result.stderr)
                    file.write_text(source.splitlines()[0] + '\n' if source.startswith('#!') else 'x = 1\n')
                    subprocess.run([sys.executable, str(ROOT / 'tools/check-syntax.py'), str(file)], check=True)


class CheckTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        spec = importlib.util.spec_from_file_location("check", ROOT / "tools/check.py")
        cls.check = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.check)

    def test_selection(self):
        qs = "dotfiles/quickshell/.config/quickshell/"
        cases = {
            qs + "settings/appearance/ShapeTab.qml": {"settings-index", "unused"},
            "tools/check-settings-index.py": {"settings-index", "syntax"},
            "tools/check-unused.py": {"unused", "tools", "syntax"},
            "dotfiles/hypr/.config/hypr/window-keys.lua": {"hypr", "syntax"},
            "scripts/lib.sh": {"hardware", "update", "platform", "syntax"},
            "scripts/hardware.sh": {"hardware", "platform", "syntax"},
            "tools/context.py": {"tools", "syntax"},
            "tools/check-syntax.py": {"tools", "syntax"},
            "system/usr/local/lib/singularity/singularity-charge": {"syntax"},
            qs + "services/ai/Ai.qml": {"unused", "processes", "ai-host", "notification-routing"},
            qs + "services/Files.qml": {"unused", "services", "processes"},
            qs + "services/Media.qml": {"unused", "services"},
            qs + "sidebar/NotificationSidebar.qml": {"unused", "processes"},
            qs + "services/Apps.qml": {"unused", "processes"},
            qs + "AiHost.qml": {"unused", "processes", "ai-host", "notification-routing"},
            qs + "services/SystemStats.qml": {"unused", "services"},
            qs + "services/Settings.qml": {"unused", "looks", "settings"},
            qs + "services/SettingsValues.js": {"unused", "js", "looks", "settings"},
            qs + "sidebar/AiSidebar.qml": {"unused", "processes"},
            qs + "services/AtomicFileWrite.qml": {"unused", "processes"},
            qs + "services/ai/ClaudeSession.qml": {"unused", "processes"},
            qs + "services/ai/RpcSession.qml": {"unused", "processes"},
            qs + "services/ai/CodexSession.qml": {"unused", "processes"},
            qs + "services/ai/HermesSession.qml": {"unused", "processes"},
            qs + "services/ai/AcpSession.qml": {"unused", "processes"},
            qs + "services/ai/AntigravitySession.qml": {"unused", "processes"},
            "tools/qml-harness.mjs": {"services", "settings", "processes"},
            qs + "scripts/ollama-claude.py": {"ollama-claude", "syntax"},
            "tools/test-ollama-claude.py": {"ollama-claude", "syntax"},
            "tools/ollama-status.py": {"ollama-status", "syntax"},
            "tools/test-ollama-status.py": {"ollama-status", "syntax"},
            qs + "scripts/calendar-events.py": {"calendar-events", "syntax"},
            "tools/test-calendar-events.py": {"calendar-events", "syntax"},
            "VERSION": {"version"},
            "scripts/version.sh": {"version", "syntax"},
            qs + "scripts/hermes-models.py": {"hermes-models", "syntax"},
            "tools/test-hermes-models.py": {"hermes-models", "syntax"},
            qs + "scripts/antigravity.py": {"antigravity", "syntax"},
            "tools/test-antigravity.py": {"antigravity", "syntax"},
            qs + "scripts/ai.py": {"ai", "syntax"},
            "tools/test-ai.py": {"ai", "syntax"},
            qs + "scripts/phone-link.py": {"phone-link", "syntax"},
            "tools/test-phone-link.py": {"phone-link", "syntax"},
            qs + "scripts/viz-capture.py": {"viz-capture", "syntax"},
            "tools/test-viz-capture.py": {"viz-capture", "syntax"},
            "wallpapers/cities/a.jpg": {"looks", "wallpapers"},
            "dotfiles/hypr/.config/hypr/wallpaper.sh": {"wallpapers", "syntax"},
            "README.md": set(),
        }
        for path, expected in cases.items():
            with self.subTest(path=path):
                self.assertEqual(set(self.check.selected([path])), expected)
        for path in ("tools/check.py", "tools/git-hooks/pre-commit"):
            self.assertEqual(self.check.selected([path]), list(self.check.CHECKS))

    def test_every_test_is_listed(self):
        """A test-* or check-* file here is a check, or one of the live tools."""
        live = {"test-shell.py", "test-sidebar-focus.py", "test-scratchpad-focus.py"}
        files = {f.name for f in (ROOT / "tools").iterdir() if re.match(r"(test|check)-", f.name)}
        listed = {Path(command.split()[-1]).name for _, _, command in self.check.CHECKS.values()}
        self.assertEqual(files - live, listed)

    def test_failure_is_reported(self):
        checks = {"good": ("", "", "true"), "bad": ("", "", "ls /nonexistent-path")}
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            self.assertEqual(self.check.run(["good", "bad"], checks), 1)
            self.assertEqual(self.check.run(["good"], checks), 0)
        self.assertIn("nonexistent-path", out.getvalue())
        self.assertIn("PASS good", out.getvalue())
        self.assertIn("failed: bad", err.getvalue())


if __name__ == "__main__":
    unittest.main()
