#!/usr/bin/env python3
"""Profile selection and hardware gates, without changing the host."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent


class PlatformTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.state = Path(self.temp.name) / 'state'
        self.env = dict(os.environ, XDG_STATE_HOME=str(self.state))

    def shell(self, body, check=True):
        return subprocess.run(['bash', '-eu', '-c', 'source ./scripts/hardware.sh\n' + body],
                              cwd=ROOT, env=self.env, text=True, capture_output=True, check=check)

    def test_selection_persists_and_auto_redetects(self):
        result = self.shell('''
            detect_machine() { echo laptop; }
            select_machine; echo "$machine"
            select_machine desktop; save_machine
            select_machine; echo "$machine"
            select_machine auto; echo "$machine"
        ''')
        self.assertEqual(result.stdout.splitlines(), ['laptop', 'desktop', 'laptop'])
        self.assertEqual((self.state / 'singularity/machine').read_text(), 'desktop\n')

    def installer(self, *args, installed=(), choices=''):
        """install.sh against a stub pacman that has `installed`."""
        stub = Path(self.temp.name) / 'bin/pacman'
        stub.parent.mkdir(exist_ok=True)
        stub.write_text('#!/bin/sh\n[ "$1" = -Qq ] && printf "%s\\n" ' + ' '.join(installed or ['base']) + '\n')
        stub.chmod(0o755)
        saved = self.state / 'singularity/install-choices'
        saved.parent.mkdir(parents=True, exist_ok=True)
        saved.write_text(choices)
        env = dict(self.env, PATH=f'{stub.parent}:{os.environ["PATH"]}')
        result = subprocess.run(['bash', 'install.sh', *args], cwd=ROOT, env=env, text=True,
                                stdin=subprocess.DEVNULL, capture_output=True, check=True)
        self.assertEqual(saved.read_text(), choices)
        sections = {}
        for block in result.stdout.split('\n\n'):
            title, _, items = block.strip().partition('\n')
            sections[title.rpartition(' (')[0]] = items.split()
        return sections

    def test_a_fresh_install_picks_few_apps(self):
        for kind in ('laptop', 'desktop'):
            with self.subTest(kind=kind):
                plan = self.installer('--dry-run', kind)
                packages = plan['Packages to install']
                for name in ('hyprland', 'quickshell-git', 'floorp-bin', 'alacritty'):
                    self.assertIn(name, packages)
                for name in ('steam', 'linux-cachyos', 'coolercontrol', 'ollama', 'ollama-cuda', 'spotify',
                             'equicord', 'vscodium-bin', 'thunderbird', 'wireguard-tools'):
                    self.assertNotIn(name, packages)
                for step in ('hibernation', 'boot-menu', 'tpm', 'dual-boot', 'codex', 'antigravity', 'webcam-off'):
                    self.assertNotIn(step, plan['Setup steps on'])
                self.assertIn('app-fixes', plan['Setup steps on'])

    def test_picked_and_installed_packages_are_kept_on(self):
        plan = self.installer('--dry-run', 'desktop', installed=('yazi',),
                              choices='+steam\n-floorp-bin\n+step:tpm\n')
        self.assertIn('steam', plan['Packages to install'])
        self.assertNotIn('floorp-bin', plan['Packages to install'])
        self.assertNotIn('yazi', plan['Packages to install'])
        self.assertIn('yazi', plan['Optional packages picked'])
        self.assertIn('tpm', plan['Setup steps on'])

    def test_multilib_only_for_what_needs_it(self):
        choices = self.state / 'singularity/install-choices'
        choices.parent.mkdir(parents=True)
        for picked, wanted in (('', 'no'), ('+gamescope\n', 'no'), ('+steam\n', 'yes'), ('+lib32-mangohud\n', 'yes')):
            choices.write_text(picked)
            result = self.shell('source ./scripts/lib.sh; machine=desktop; '
                                'if multilib_wanted; then echo yes; else echo no; fi')
            self.assertEqual(result.stdout.strip(), wanted, picked)

    def test_quiet_keeps_output_in_the_log_and_the_status(self):
        log = Path(self.temp.name) / 'log'
        result = self.shell(f'source ./scripts/lib.sh; run_log={log}; note detail; '
                            'quiet echo fine; quiet sh -c "echo broken; exit 3" || echo "status $?"')
        self.assertEqual(result.stdout, 'status 3\n')
        self.assertEqual(result.stderr, 'broken\n')
        self.assertEqual(log.read_text().split(), ['detail', 'fine', 'broken'])

    def test_app_fixes_declare_when_they_apply(self):
        for fix in sorted((ROOT / 'scripts/apps').glob('*.sh')):
            with self.subTest(fix=fix.name):
                self.assertTrue(fix.read_text().startswith('# '))
                self.shell(f'source {fix}; declare -F applies apply')

    def test_missing_tools_skip_what_was_declined_and_name_packages(self):
        saved = self.state / 'singularity/install-choices'
        saved.parent.mkdir(parents=True, exist_ok=True)
        script = ROOT / 'dotfiles/singularity/.config/singularity/missing-tools.sh'
        for choices, cava in (('', True), ('-cava\n', False)):
            saved.write_text(choices)
            # every tool is missing
            body = 'command() { return 1; }; export -f command; bash "$1"'
            result = subprocess.run(['bash', '-c', body, '_', str(script)],
                                    env=self.env, text=True, capture_output=True, check=True)
            rows = result.stdout.splitlines()
            self.assertIn('wl-copy wl-clipboard', rows)
            self.assertEqual('cava cava' in rows, cava)

    def test_needed_packages_cant_be_removed_whatever_their_name(self):
        stub = Path(self.temp.name) / 'bin/pacman'
        stub.parent.mkdir(exist_ok=True)
        stub.write_text("""#!/bin/sh
case $1 in
  -Qeq) printf '%s\\n' base cava hyprland-git ;;
  -Qqo) echo hyprland-git; exit 1 ;;
  -Rns) echo "removed $4" ;;
esac
""")
        stub.chmod(0o755)
        env = dict(self.env, PATH=f'{stub.parent}:{os.environ["PATH"]}')
        for package, removed in (('cava', True), ('hyprland-git', False), ('base', False), ('absent', False)):
            result = subprocess.run(['bash', 'system/usr/local/lib/singularity/singularity-remove', package],
                                    cwd=ROOT, env=env, text=True, capture_output=True)
            self.assertEqual((result.returncode, result.stdout), (0, f'removed {package}\n') if removed else (1, ''))

    def test_invalid_profile_fails_closed(self):
        self.assertEqual(self.shell('select_machine toaster', check=False).returncode, 2)
        path = self.state / 'singularity/machine'
        path.parent.mkdir(parents=True)
        path.write_text('echo unsafe\n')
        self.assertEqual(self.shell('machine_type', check=False).returncode, 2)
        self.assertEqual(self.shell('select_machine laptop; echo "$machine"').stdout, 'laptop\n')

    def test_policy_and_hardware_matrix(self):
        for kind in ('laptop', 'desktop'):
            for caps in ('', 'lid battery touchpad backlight intel-gpu', 'nvidia ahci wifi bluetooth'):
                with self.subTest(kind=kind, caps=caps):
                    result = self.shell('''
                        has() { [[ " $CAPS " == *" $1 "* ]]; }
                        machine=$KIND; save_machine
                        platform_json
                        machine_lists "$machine"
                    '''.replace('$CAPS', caps).replace('$KIND', kind))
                    lines = result.stdout.splitlines()
                    inventory = json.loads(lines[0])
                    self.assertEqual(inventory['type'], kind)
                    self.assertEqual(inventory['features']['lid'], kind == 'laptop' and 'lid' in caps.split())
                    self.assertEqual(inventory['features']['cooling'], kind == 'desktop')
                    self.assertEqual(inventory['features']['hibernate-setup'], kind == 'laptop')
                    self.assertEqual(inventory['features']['early-nvidia'], kind == 'desktop' and 'nvidia' in caps.split())
                    self.assertEqual('packages/desktop.txt' in lines, kind == 'desktop')
                    self.assertEqual(inventory['features']['gaming'], kind == 'desktop')
                    self.assertEqual('packages/gaming/base.txt' in lines, kind == 'desktop')
                    self.assertEqual('packages/gaming/nvidia.txt' in lines, kind == 'desktop' and 'nvidia' in caps.split())
                    self.assertEqual('packages/gaming/intel-gpu.txt' in lines, kind == 'desktop' and 'intel-gpu' in caps.split())
                    self.assertEqual('packages/hardware/nvidia.txt' in lines, 'nvidia' in caps.split())
                    self.assertEqual('packages/hardware/backlight.txt' in lines, 'backlight' in caps.split())

    def test_preview_has_no_side_effects(self):
        for kind in ('laptop', 'desktop', 'auto'):
            result = subprocess.run(['bash', 'install.sh', '--plan', kind], cwd=ROOT,
                                    env=self.env, text=True, capture_output=True, check=True)
            self.assertIn('Profile:', result.stdout)
            self.assertIn('Idle defaults:', result.stdout)
            self.assertFalse(self.state.exists())

    def test_compositor_gates_defaults_and_overrides(self):
        script = '''
            local supported = arg[1] == 'yes'
            package.loaded.shared = {
                has = function() return supported end,
                allows = function() return supported end,
            }
            local configs, binds, gestures = {}, {}, 0
            hl = {
                config = function(c) table.insert(configs, c) end,
                bind = function(k) table.insert(binds, k) end,
                gesture = function() gestures = gestures + 1 end,
            }
            dofile('dotfiles/hypr/.config/hypr/platform.lua')
            hl.config({input = {kb_layout = 'us', touchpad = {tap_to_click = true}}, gestures = {workspace_swipe_invert = false}})
            hl.config({input = {touchpad = {natural_scroll = true}}})
            hl.bind('switch:on:Lid Switch')
            hl.bind('XF86MonBrightnessUp')
            hl.bind('SUPER + E')
            hl.gesture({fingers = 3})
            assert(configs[1].input.kb_layout == 'us')
            assert((configs[1].input.touchpad ~= nil) == supported)
            assert((configs[2].input.touchpad ~= nil) == supported)
            assert((configs[1].gestures ~= nil) == supported)
            assert(#binds == (supported and 3 or 1))
            assert(gestures == (supported and 1 or 0))
        '''
        path = Path(self.temp.name) / 'gates.lua'
        path.write_text(script)
        for supported in ('yes', 'no'):
            subprocess.run(['lua', str(path), supported], cwd=ROOT, check=True)


if __name__ == '__main__':
    unittest.main()
