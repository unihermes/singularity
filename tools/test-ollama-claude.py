#!/usr/bin/env python3
"""Claude Code on Ollama: nothing of the Claude account reaches it, and the repeated-command hook."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/ollama-claude.py'
spec = importlib.util.spec_from_file_location('ollama_claude', SCRIPT)
agent = importlib.util.module_from_spec(spec)
spec.loader.exec_module(agent)


class LaunchTest(unittest.TestCase):
    def launch(self, **env):
        with mock.patch.dict('os.environ', env):
            return agent.launch(['-p', '--model', 'gemma4:12b', '--resume', 'x'])

    def test_account_and_other_providers_are_left_out(self):
        _, env = self.launch(ANTHROPIC_API_KEY='sk-real', CLAUDE_CODE_OAUTH_TOKEN='real',
                             CLAUDE_CODE_USE_BEDROCK='1', ANTHROPIC_BASE_URL='https://example.com')
        self.assertEqual(env['ANTHROPIC_BASE_URL'], 'http://127.0.0.1:11434')
        self.assertEqual(env['ANTHROPIC_API_KEY'], '')
        self.assertNotIn('CLAUDE_CODE_OAUTH_TOKEN', env)
        self.assertNotIn('CLAUDE_CODE_USE_BEDROCK', env)

    def test_own_claude_folder(self):
        _, env = self.launch(XDG_STATE_HOME='/state', CLAUDE_CONFIG_DIR='/home/me/.claude')
        self.assertEqual(env['CLAUDE_CONFIG_DIR'], '/state/singularity/ollama-claude')

    def test_every_model_name_is_the_local_one(self):
        command, env = self.launch()
        for name in ('OPUS', 'SONNET', 'HAIKU', 'FABLE'):
            self.assertEqual(env[f'ANTHROPIC_DEFAULT_{name}_MODEL'], 'gemma4:12b')
        settings = json.loads(command[command.index('--settings') + 1])
        self.assertEqual(settings['env']['ANTHROPIC_BASE_URL'], 'http://127.0.0.1:11434')

    def test_context_matches_the_service(self):
        conf = (ROOT / 'system/etc/systemd/system/ollama.service.d/context.conf').read_text()
        self.assertIn(f'OLLAMA_CONTEXT_LENGTH={agent.CONTEXT}"', conf)


class RepeatTest(unittest.TestCase):
    def run_all(self, *commands):
        with tempfile.TemporaryDirectory() as folder:
            return [agent.repeats({'session_id': 's', 'tool_input': {'command': c}}, Path(folder)) for c in commands]

    def test_third_identical_command_is_flagged(self):
        first, second, third = self.run_all('ls', 'ls', 'ls')
        self.assertIsNone(first or second)
        self.assertIn('3 times', third['hookSpecificOutput']['additionalContext'])

    def test_a_different_command_breaks_the_run(self):
        self.assertEqual(self.run_all('ls', 'ls', 'pwd', 'ls'), [None] * 4)


if __name__ == '__main__':
    unittest.main()
