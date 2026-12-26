#!/usr/bin/env python3
"""The sidebar's list of Hermes's models."""
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('models', ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/hermes-models.py')
models = importlib.util.module_from_spec(spec)
spec.loader.exec_module(models)


class HermesModelTests(unittest.TestCase):
    def test_the_default_under_its_auto_name_is_left_out(self):
        self.assertEqual(models.choices({'availableModels': [
            {'modelId': 'auto:nous/x', 'name': 'Auto · nous/x'}, {'modelId': 'nous:nous/x', 'name': 'Nous · free · nous/x'},
            {'modelId': 'custom:local'}, {}]}), [
                {'value': 'nous:nous/x', 'text': 'Nous · free · nous/x', 'short': 'nous/x'},
                {'value': 'custom:local', 'text': 'custom:local', 'short': 'custom:local'}])
        self.assertEqual(models.choices(None), [])

    def test_no_hermes_is_an_empty_list(self):
        self.assertEqual(models.choices(models.ask('/nonexistent/hermes')), [])


if __name__ == '__main__':
    unittest.main()
