#!/usr/bin/env python3
"""The wallpaper series: series.tsv, what login draws from, and the installer's checkout."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = 'dotfiles/hypr/.config/hypr/wallpaper.sh'


def rows():
    lines = (ROOT / 'wallpapers/series.tsv').read_text().splitlines()
    return [line.split('\t') for line in lines if not line.startswith('#')]


class WallpaperTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.temp = Path(temp.name)
        self.repo = self.temp / 'repo'
        for path in ('lakes/a.jpg', 'lakes/b.jpg', 'red_hills/c.jpg', 'own.png'):
            image = self.repo / 'wallpapers' / path
            image.parent.mkdir(parents=True, exist_ok=True)
            image.write_text(path)
        (self.repo / 'wallpapers/series.tsv').write_text('# note\nlakes\tBig lakes\t1\tblue\nred_hills\tHills\t1\tred\n')
        for path in (SCRIPT, 'install.sh', 'scripts', 'dotfiles/singularity/.config/singularity'):
            target = self.repo / path
            target.parent.mkdir(parents=True, exist_ok=True)
            (shutil.copytree if (ROOT / path).is_dir() else shutil.copy)(ROOT / path, target)
        self.env = dict(os.environ, HOME=str(self.temp), XDG_STATE_HOME=str(self.temp / 'state'),
                        GIT_CONFIG_GLOBAL=os.devnull)
        for key in ('GIT_DIR', 'GIT_INDEX_FILE', 'GIT_WORK_TREE', 'GIT_PREFIX'):
            self.env.pop(key, None)

    def run_in(self, cwd, *command):
        return subprocess.run(command, cwd=cwd, env=self.env, text=True, capture_output=True, check=True).stdout

    def test_every_series_is_described_and_names_are_unique(self):
        listed = subprocess.run(['git', 'ls-files', 'wallpapers'], cwd=ROOT, text=True,
                                capture_output=True, check=True).stdout.split()
        images = [Path(path) for path in listed if not path.endswith('.tsv')]
        self.assertEqual({path.parts[1] for path in images}, {row[0] for row in rows()})
        self.assertEqual(len({path.name for path in images}), len(images))
        for key, _, size, _ in rows():
            files = [ROOT / path for path in images if path.parts[1] == key]
            if all(file.exists() for file in files):
                self.assertAlmostEqual(int(size), sum(f.stat().st_size for f in files) / 1e6, delta=1, msg=key)

    def test_list_names_each_images_series(self):
        out = self.run_in(self.repo, 'bash', SCRIPT, 'list').splitlines()
        self.assertEqual([line.split('\t')[:2] for line in out],
                         [['lakes', 'Big lakes'], ['lakes', 'Big lakes'], ['', ''], ['red_hills', 'Hills']])

    def login(self, state):
        """The image wallpaper.sh puts up at login with this wallpaper.state."""
        saved = self.temp / 'state/singularity/wallpaper.state'
        saved.parent.mkdir(parents=True, exist_ok=True)
        saved.write_text(state)
        # its functions and login step, with the part that needs a screen left out
        source = (self.repo / SCRIPT).read_text().replace('\ncase "${1:-login}"', '\nshow() { echo "$1"; }\ncase "${1:-login}"')
        script = self.repo / Path(SCRIPT).with_name('login.sh')
        script.write_text(source)
        return Path(self.run_in(self.repo, 'bash', str(script)).strip()).name

    def test_login_draws_from_the_picked_series(self):
        self.assertEqual({self.login('shuffle=1\nseries=red_hills\n') for _ in range(8)}, {'c.jpg'})
        self.assertLessEqual({self.login('shuffle=1\nseries=lakes\n') for _ in range(8)}, {'a.jpg', 'b.jpg'})
        # a picked series that isn't here, and none picked: all of them
        for series in ('gone', ''):
            self.assertGreater(len({self.login(f'shuffle=1\nseries={series}\n') for _ in range(25)}), 1)

    def test_login_finds_a_saved_image_that_moved(self):
        self.assertEqual(self.login(f'shuffle=0\nwallpaper={self.repo}/wallpapers/c.jpg\n'), 'c.jpg')

    def test_the_installer_downloads_only_the_picked_series(self):
        for command in (('init', '-q', '-b', 'main'), ('add', '.'),
                        ('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-qm', 'start'),
                        ('config', 'uploadpack.allowFilter', 'true'),
                        ('config', 'uploadpack.allowAnySHA1InWant', 'true')):
            self.run_in(self.repo, 'git', *command)
        self.run_in(self.temp, 'git', 'clone', '-q', '--filter=blob:none', '--sparse', f'file://{self.repo}', 'clone')
        clone = self.temp / 'clone'
        self.assertFalse((clone / 'scripts').exists())
        self.run_in(clone, 'bash', 'install.sh', '--help')
        self.assertTrue((clone / 'scripts/lib.sh').exists())
        here = lambda: sorted(p.name for p in (clone / 'wallpapers').rglob('*.*'))
        self.assertEqual(here(), ['own.png', 'series.tsv'])

        choices = self.temp / 'state/singularity/install-choices'
        choices.parent.mkdir(parents=True, exist_ok=True)
        def setup(saved):
            choices.write_text(saved)
            self.run_in(clone, 'bash', '-euc', 'source scripts/lib.sh; source scripts/choices.sh; '
                        'source scripts/install/wallpapers.sh; wallpaper_choices; setup_wallpapers')
        setup('-wallpapers:lakes\n')
        self.assertEqual(here(), ['c.jpg', 'own.png', 'series.tsv'])
        missing = self.run_in(clone, 'git', 'rev-list', '--objects', '--all', '--missing=print')
        self.assertEqual(missing.count('?'), 2)
        self.assertEqual(self.run_in(clone, 'git', 'status', '--porcelain'), '')
        setup('')
        self.assertEqual(here(), ['a.jpg', 'b.jpg', 'c.jpg', 'own.png', 'series.tsv'])


if __name__ == '__main__':
    unittest.main()
