#!/usr/bin/env python3
"""Run Claude Code on the local Ollama server; its arguments pass straight on.

It has a Claude folder of its own, with no sign-in in it, and every request goes
to this machine, so a local model never uses the Claude account or its limits.

`ollama-claude.py repeats` is the hook run after each command: a model that has
run the same one REPEAT_LIMIT times in a row is told to stop.
"""
import json
import os
from pathlib import Path
import shlex
import sys

OLLAMA = 'http://127.0.0.1:11434'
# As set for ollama.service in system/etc/systemd/system/ollama.service.d/context.conf
CONTEXT = 32768
REPLY = 8192
# The rest crowd a small context or need Anthropic's servers.
TOOLS = 'Bash,Read,Edit,Write,Glob,Grep'
REPEAT_LIMIT = 3


def config_dir():
    state = os.environ.get('XDG_STATE_HOME') or os.path.expanduser('~/.local/state')
    return Path(state) / 'singularity' / 'ollama-claude'


def local_env(model):
    env = {'ANTHROPIC_BASE_URL': OLLAMA, 'ANTHROPIC_AUTH_TOKEN': 'ollama', 'ANTHROPIC_API_KEY': '',
           'CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC': '1',
           # nothing at the head of the prompt that changes, so Ollama can reuse what it has read
           'CLAUDE_CODE_ATTRIBUTION_HEADER': '0',
           'CLAUDE_CODE_MAX_CONTEXT_TOKENS': str(CONTEXT), 'CLAUDE_CODE_MAX_OUTPUT_TOKENS': str(REPLY),
           # a model loading, or a long prompt on a slow machine, takes a while to answer
           'API_TIMEOUT_MS': '3600000'}
    # background work, such as titles, uses the same model
    return env | {f'ANTHROPIC_DEFAULT_{name}_MODEL': model for name in ('OPUS', 'SONNET', 'HAIKU', 'FABLE') if model}


def launch(args):
    """The command and environment for one session."""
    model = args[args.index('--model') + 1] if '--model' in args else ''
    local = local_env(model)
    env = {k: v for k, v in os.environ.items() if not k.startswith(('ANTHROPIC_', 'CLAUDE'))}
    env |= local | {'CLAUDE_CONFIG_DIR': str(config_dir())}
    hook = shlex.join(['python3', str(Path(__file__).resolve()), 'repeats'])
    # given as settings too, so a project's own can't point it elsewhere
    settings = {'env': local, 'hooks': {'PostToolUse': [
        {'matcher': 'Bash', 'hooks': [{'type': 'command', 'command': hook}]}]}}
    return ['claude', *args, '--tools', TOOLS, '--strict-mcp-config', '--settings', json.dumps(settings)], env


def repeats(event, folder):
    """The hook's answer to a command just run, or None."""
    path = folder / 'repeats' / (event['session_id'] + '.json')
    command = (event.get('tool_input') or {}).get('command', '')
    try:
        last = json.loads(path.read_text())
    except (OSError, ValueError):
        last = {}
    count = last.get('count', 0) + 1 if last.get('command') == command else 1
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({'command': command, 'count': count}))
    if count < REPEAT_LIMIT:
        return None
    return {'hookSpecificOutput': {'hookEventName': 'PostToolUse', 'additionalContext':
            f'This exact command has now run {count} times in a row. Do not run it again: use what its '
            'output shows, try a different command, or finish and reply.'}}


def main():
    if sys.argv[1:] == ['repeats']:
        answer = repeats(json.load(sys.stdin), config_dir())
        if answer:
            print(json.dumps(answer))
        return
    config_dir().mkdir(parents=True, exist_ok=True)
    command, env = launch(sys.argv[1:])
    os.execvpe(command[0], command, env)


if __name__ == '__main__':
    main()
