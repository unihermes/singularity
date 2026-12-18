#!/usr/bin/env python3
"""Start the independent chat host once and forward sidebar commands."""
import fcntl
import os
from pathlib import Path
import subprocess
import sys
import time


def command(config, args):
    """The IPC call for the arguments, or None when they ask for nothing."""
    if len(args) > 0 and args[0] == 'close':
        return ['qs', 'ipc', '-p', config, 'call', 'chat', 'close']
    if len(args) > 2 and args[0] == 'open':
        return ['qs', 'ipc', '-p', config, 'call', 'chat', 'open', args[1], args[2]]
    if len(args) > 0 and args[0] == 'toggle':
        return ['qs', 'ipc', '-p', config, 'call', 'chat', 'toggle', args[1] if len(args) > 1 else '']
    return None


def start(config, runtime):
    """Start the host if nothing answers on its IPC, then wait for it."""
    probe = ['qs', 'ipc', '-p', config, 'show']
    with (runtime / 'singularity-ai-host.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if subprocess.run(probe, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
            return
        subprocess.run(['python3', str(Path.home() / '.config/singularity/state-paths.py')], check=True)
        with (runtime / 'singularity-ai-host.log').open('a') as log:
            subprocess.Popen(['sh', '-c', 'SINGULARITY_AI_HOST=$$ exec "$@"', 'sh', 'qs', '-n', '-p', config],
                             start_new_session=True, stdin=subprocess.DEVNULL, stdout=log, stderr=log)
        for _ in range(100):
            if subprocess.run(probe, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
                return
            time.sleep(0.05)
        raise SystemExit('Chat host failed to start; see ' + str(runtime / 'singularity-ai-host.log'))


def main():
    config = sys.argv[1]
    runtime = Path(os.environ['XDG_RUNTIME_DIR'])
    call = command(config, sys.argv[2:])
    # a running host answers the call at once; only a failed one starts it
    if call and subprocess.run(call, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
        return
    start(config, runtime)
    if call:
        subprocess.run(call, check=True)


if __name__ == '__main__':
    main()
