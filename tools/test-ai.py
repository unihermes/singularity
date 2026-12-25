#!/usr/bin/env python3
"""The sidebar's past conversations keep every message the user wrote."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('ai', ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/ai.py')
ai = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ai)


class HistoryTests(unittest.TestCase):
    def load(self, *texts):
        with tempfile.TemporaryDirectory() as root:
            folder = Path(ai.project_dir('/x', root))
            folder.mkdir(parents=True)
            (folder / 's.jsonl').write_text(''.join(
                json.dumps({'type': 'user', 'message': {'content': [{'type': 'text', 'text': t}]}}) + '\n' for t in texts))
            return [r['text'] for r in ai.history('/x', 's', root)], ai.sessions('/x', root)

    def test_text_starting_with_a_tag_is_kept(self):
        rows, sessions = self.load('<div>why?</div>', '<pasted_content id="1">\nlog line\n</pasted_content>\nfix it')
        self.assertEqual(rows, ['<div>why?</div>', 'log line\nfix it'])
        self.assertEqual(sessions[0]['turns'], 2)

    def test_the_clis_own_wrappers_are_left_out(self):
        rows, sessions = self.load('<command-name>/clear</command-name>', '<bash-input>ls</bash-input>',
                                   '<task-notification>\ndone', '<system-reminder>x</system-reminder>')
        self.assertEqual((rows, sessions), ([], []))


if __name__ == '__main__':
    unittest.main()
