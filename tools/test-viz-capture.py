#!/usr/bin/env python3
"""viz-capture.py against stand-ins for pw-dump and pw-record: the sound keeps
coming through a slow or failed scan, and streams switch, return and end."""
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/viz-capture.py'

# prints streams.json; the first line of `mode` makes it slow or broken
PW_DUMP = '''#!/usr/bin/env python3
import os, pathlib, sys, time
d = pathlib.Path(os.environ["VIZ_TEST"])
with open(d / "pids", "a") as f: f.write(f"{os.getpid()}\\n")
with open(d / "scans", "a") as f: f.write("scan\\n")
mode = (d / "mode").read_text()
if mode == "slow": time.sleep(1.5)
if mode == "hang": time.sleep(60)
if mode == "broken": sys.exit("no")
sys.stdout.write((d / "streams.json").read_text())
'''

# every 10 ms, frames of the level in level-<serial>; ends when that file goes
PW_RECORD = '''#!/usr/bin/env python3
import array, os, pathlib, sys, time
d = pathlib.Path(os.environ["VIZ_TEST"])
with open(d / "pids", "a") as f: f.write(f"{os.getpid()}\\n")
level = d / ("level-" + sys.argv[sys.argv.index("--target") + 1])
try:
    while True:
        sys.stdout.buffer.write(array.array("h", [int(level.read_text())] * 200).tobytes())
        sys.stdout.buffer.flush()
        time.sleep(0.01)
except (FileNotFoundError, BrokenPipeError):
    os._exit(0)
'''


def alive(pid):
    try:
        return Path(f'/proc/{pid}/stat').read_text().rsplit(')', 1)[1].split()[0] != 'Z'
    except (FileNotFoundError, ProcessLookupError):
        return False


class VizCaptureTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        for name, body in (('pw-dump', PW_DUMP), ('pw-record', PW_RECORD)):
            (self.dir / name).write_text(body)
            (self.dir / name).chmod(0o755)
        self.put('mode', '')
        self.put('pids', '')
        self.put('scans', '')

    def put(self, name, text):
        # whole at once, as the stand-ins read these at any time
        (self.dir / (name + '.new')).write_text(text)
        (self.dir / (name + '.new')).rename(self.dir / name)

    def streams(self, **levels):
        """what plays: serial -> (name, level)"""
        for serial, (_, level) in levels.items():
            self.put('level-' + serial, str(level))
        self.put('streams.json', json.dumps([{'info': {'state': 'running', 'props': {
            'media.class': 'Stream/Output/Audio', 'application.name': 'Player',
            'object.serial': serial, 'media.name': name}}} for serial, (name, _) in levels.items()]))

    def start(self, *args):
        self.proc = subprocess.Popen([sys.executable, str(SCRIPT), 'player', *args], stdout=subprocess.PIPE,
            env={**os.environ, 'PATH': f"{self.dir}:{os.environ['PATH']}", 'VIZ_TEST': str(self.dir)})
        self.addCleanup(self.proc.stdout.close)
        self.addCleanup(self.proc.wait)
        self.addCleanup(self.proc.kill)

    def listen(self, seconds):
        """[(when, level)] of what comes out in that time"""
        out, end = [], time.monotonic() + seconds
        while (left := end - time.monotonic()) > 0:
            if select.select([self.proc.stdout], [], [], left)[0]:
                data = os.read(self.proc.stdout.fileno(), 1 << 16)
                if not data:
                    break
                out.append((time.monotonic(), int.from_bytes(data[-2:], 'little', signed=True)))
        return out

    def hear(self, level, timeout=5):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if any(l == level for _, l in self.listen(0.1)):
                return
        self.fail(f'level {level} was never heard')

    def wait_scans(self, more):
        """until `more` further scans have started, still reading the sound"""
        want = (self.dir / 'scans').read_text().count('\n') + more
        end = time.monotonic() + 12
        while (self.dir / 'scans').read_text().count('\n') < want:
            self.assertLess(time.monotonic(), end, 'no further scan')
            self.listen(0.05)

    def test_sound_flows_through_slow_and_failed_scans(self):
        self.streams(s1=('Song', 1000))
        self.start()
        self.hear(1000)
        for mode in ('slow', 'broken'):
            self.put('mode', mode)
            self.wait_scans(1)
            heard = self.listen(1.8)
            gaps = [b[0] - a[0] for a, b in zip(heard, heard[1:])]
            self.assertGreater(len(heard), 50, mode)
            self.assertLess(max(gaps), 0.5, mode)

    def test_a_scan_that_hangs_is_given_up(self):
        self.streams(s1=('Song', 1000))
        self.start()
        self.hear(1000)
        self.put('mode', 'hang')
        self.wait_scans(1)
        self.put('mode', '')
        self.streams(s1=('Song', 0), s2=('Other', 2000))
        self.hear(2000, 9)

    def test_switches_to_the_stream_that_sounds_and_prefers_the_titled_one(self):
        self.streams(s1=('Quiet tab', 0), s2=('Loud tab', 2000))
        self.start('quiet tab')
        self.hear(2000)
        self.put('level-s1', '1000')
        self.hear(1000)
        self.listen(0.3)
        self.assertEqual({l for _, l in self.listen(0.5)}, {1000})

    def test_a_stream_that_ends_comes_back(self):
        self.streams(s1=('Song', 1000))
        self.start()
        self.hear(1000)
        self.streams()
        (self.dir / 'level-s1').unlink()
        self.listen(0.3)
        self.assertEqual(self.listen(0.5), [])
        self.streams(s3=('Song', 3000))
        self.hear(3000)

    def test_ends_with_its_reader_and_leaves_nothing_running(self):
        for how in ('reader', 'terminate'):
            with self.subTest(how):
                self.put('mode', '')
                self.streams(s1=('Song', 1000))
                self.start()
                self.hear(1000)
                self.put('mode', 'hang')
                self.wait_scans(1)
                if how == 'reader':
                    self.proc.stdout.close()
                else:
                    self.proc.terminate()
                self.proc.wait(4)
                end = time.monotonic() + 2
                pids = (self.dir / 'pids').read_text().split()
                while any(alive(p) for p in pids) and time.monotonic() < end:
                    time.sleep(0.05)
                self.assertEqual([p for p in pids if alive(p)], [])


def main():
    """each test in a process of its own, all at once: they mostly wait"""
    names = unittest.defaultTestLoader.getTestCaseNames(VizCaptureTests)
    runs = [subprocess.Popen([sys.executable, __file__, f'VizCaptureTests.{name}'],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) for name in names]
    outputs = [run.communicate()[0] for run in runs]
    print('\n'.join(outputs))
    return any(run.returncode for run in runs)


if __name__ == '__main__':
    if len(sys.argv) > 1:
        unittest.main()
    raise SystemExit(main())
