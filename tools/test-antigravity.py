#!/usr/bin/env python3
"""The sidebar's Antigravity helper: its settings, models and limits."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('antigravity', ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/antigravity.py')
antigravity = importlib.util.module_from_spec(spec)
spec.loader.exec_module(antigravity)


class AntigravityTests(unittest.TestCase):
    def test_settings_keep_the_users_but_ask_before_edits(self):
        user = {'colorScheme': 'x', 'toolPermission': 'always-proceed', 'agentMode': 'auto',
                'permissions': {'allow': ['command(git status)'], 'ask': ['command(rm)']}}
        self.assertEqual(antigravity.settings(user), {'colorScheme': 'x', 'permissions': {
            'allow': ['command(git status)'], 'ask': ['write_file(*)', 'command(rm)']}})
        self.assertEqual(user['permissions']['ask'], ['command(rm)'])
        self.assertEqual(antigravity.settings({'permissions': None}), {'permissions': {'ask': ['write_file(*)']}})

    def test_the_window_sudo_is_first_on_path(self):
        first = antigravity.environment({'PATH': '/usr/bin'})['PATH'].split(':')[0]
        self.assertTrue((Path(first) / 'sudo').stat().st_mode & 0o100)

    def test_models_are_one_row_with_their_levels(self):
        text = 'g-high\tGemini G (High)\ng-low\tGemini G (Low)\nclaude-x\tClaude X (Thinking)\nnoise\n'
        self.assertEqual(antigravity.models(text), [
            {'value': 'g', 'text': 'Gemini G', 'levels': ['low', 'high']},
            {'value': 'claude-x', 'text': 'Claude X (Thinking)', 'levels': []}])

    def test_usage_names_the_group_only_when_there_are_several(self):
        week = {'window': 'weekly', 'remaining_fraction': 0.75, 'reset_time': '2027-01-01T00:00:00Z'}
        group = {'name': 'Gemini Models', 'buckets': [week, {'window': '5h', 'remaining_fraction': 1}, {}]}
        wrap = lambda *groups: {'command': {'data': {'groups': list(groups)}}}
        self.assertEqual(antigravity.usage(wrap(group)), [
            {'label': 'Week', 'used': 0.25, 'resets': 1798761600}, {'label': '5 hours', 'used': 0, 'resets': 0}])
        self.assertEqual(antigravity.usage(wrap(group, {'name': 'Claude', 'buckets': []}))[0]['label'], 'Gemini week')
        self.assertEqual(antigravity.usage({}), [])


if __name__ == '__main__':
    unittest.main()
