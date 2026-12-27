#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the owned settings file read path, including legacy migration bounds."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time


def main():
    root = Path(__file__).resolve().parents[1]
    assert os.environ.get('QT_QPA_PLATFORM') == 'offscreen', 'Use the isolated offscreen runner.'
    with tempfile.TemporaryDirectory(prefix='punchi-settings-store-') as directory:
        work = Path(directory)
        config = work / 'config-tree'
        config.mkdir()
        for name in ('config', 'services', 'adapters'):
            shutil.copytree(root / name, config / name)
        pragmas = '\n'.join(line for line in (root / 'shell.qml').read_text().splitlines()
                            if line.startswith('//@ pragma '))
        (config / 'shell.qml').write_text(pragmas + '\n' + '''import QtQuick
import Quickshell
import Quickshell.Io
import "config"
import "services"
ShellRoot {
    PunchiShellSettings { id: settings }
    PunchiSettingsStore { id: store; settings: settings }
    IpcHandler {
        target: "store"
        function snapshot(): string {
            return JSON.stringify({ready: store.ready, settings: settings.snapshot()})
        }
        function setPanelMode(): bool {
            settings.panelItemModes = {wifi: "shown", storage: "hidden"}
            settings.panelShowAll = true
            return true
        }
        function setKeepOpen(value: bool): bool {
            settings.controlCenterKeepOpen = value
            return true
        }
        function setEdgeMargin(value: int): bool {
            settings.edgeMargin = value
            return true
        }
        function setSize(value: int): bool {
            settings.sizePercent = value
            return true
        }
    }
}
''')
        profile = work / 'profile'
        profile.mkdir()
        env = os.environ.copy()
        env['PUNCHI_PROFILE_DIR'] = str(profile)
        env.pop('WAYLAND_DISPLAY', None)
        log_path = work / 'runtime.log'

        def run_shell(predicate, action=None):
            with log_path.open('w') as log:
                process = subprocess.Popen(['qs', '--path', str(config), '--no-color'],
                                           env=env, stdout=log, stderr=log)
                try:
                    deadline = time.monotonic() + 8
                    acted = False
                    while time.monotonic() < deadline:
                        if process.poll() is not None:
                            raise RuntimeError(log_path.read_text())
                        result = subprocess.run(
                            ['qs', 'ipc', '--path', str(config), 'call', 'store', 'snapshot'],
                            capture_output=True, text=True, timeout=3)
                        if result.returncode == 0:
                            try:
                                state = json.loads(result.stdout)
                            except json.JSONDecodeError:
                                state = None
                            if state and state['ready']:
                                if action is not None and not acted:
                                    action()
                                    acted = True
                                if predicate(state):
                                    return state
                        time.sleep(0.05)
                    raise RuntimeError(log_path.read_text() + '\nSettings store did not start.')
                finally:
                    process.terminate()
                    try:
                        process.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait()

        legacy = profile / 'punchi-shell.json'
        current = profile / 'punchi-dock-quickshell.json'
        legacy.write_text(json.dumps({'version': 11, 'sizePercent': 125, 'dockEdge': 'left'}))
        # The migration write is asynchronous. Requiring the file before the
        # runner returns keeps qs alive until QSaveFile commits; waiting after
        # the process is terminated can never observe that write.
        state = run_shell(lambda value: value['settings']['sizePercent'] == 125
                          and current.exists())
        assert state['settings']['dockEdge'] == 'left', state
        assert current.exists(), 'Legacy migration did not write the current profile'
        assert legacy.exists(), 'Legacy migration removed the backup'
        assert json.loads(current.read_text())['sizePercent'] == 125

        # A profile that stored only the old numeric control-centre scale
        # migrates to Custom while loading, with its percentage intact.
        current.write_text(json.dumps({'version': 17, 'controlCenterScale': 120}))
        state = run_shell(lambda value: value['settings']['controlCenterCustom'] is True
                          and value['settings']['controlCenterScale'] == 120
                          and json.loads(current.read_text()).get('controlCenterMode') == 'medium')
        assert state['settings']['controlCenterMode'] == 'medium', state
        assert state['settings']['controlCenterCustom'] is True, state
        migrated = json.loads(current.read_text())
        assert migrated['controlCenterMode'] == 'medium', migrated
        assert migrated['controlCenterCustom'] is True, migrated
        assert migrated['controlCenterScale'] == 120, migrated

        # Changing only edge distance must persist without an unrelated setting.
        current.write_text(json.dumps({'version': 21, 'controlCenterLayout': 'split',
                                       'panelMode': 'overlay'}))
        def set_margin():
            subprocess.run(['qs', 'ipc', '--path', str(config), 'call',
                            'store', 'setEdgeMargin', '24'],
                           env=env, capture_output=True, text=True,
                           check=True, timeout=3)
        state = run_shell(lambda value: value['settings']['edgeMargin'] == 24
                          and json.loads(current.read_text()).get('edgeMargin') == 24,
                          action=set_margin)
        assert state['settings']['controlCenterLayout'] == 'split', state
        assert state['settings']['panelMode'] == 'overlay', state
        state = run_shell(lambda value: value['settings']['edgeMargin'] == 24)
        assert state['settings']['controlCenterLayout'] == 'split', state

        def set_panel_mode():
            subprocess.run(['qs', 'ipc', '--path', str(config), 'call', 'store', 'setPanelMode'],
                           env=env, capture_output=True, text=True, check=True, timeout=3)
        state = run_shell(lambda value: value['settings']['panelItemModes'].get('wifi') == 'shown'
                          and json.loads(current.read_text()).get('panelShowAll') is True,
                          action=set_panel_mode)
        assert state['settings']['edgeMargin'] == 24, state
        state = run_shell(lambda value: value['settings']['panelItemModes'].get('storage') == 'hidden')
        assert state['settings']['panelShowAll'] is True, state

        def set_keep_open():
            subprocess.run(['qs', 'ipc', '--path', str(config), 'call',
                            'store', 'setKeepOpen', 'true'],
                           env=env, capture_output=True, text=True,
                           check=True, timeout=3)
        state = run_shell(lambda value: value['settings']['controlCenterKeepOpen'] is True
                          and json.loads(current.read_text()).get('controlCenterKeepOpen') is True,
                          action=set_keep_open)
        assert state['settings']['edgeMargin'] == 24, state
        state = run_shell(lambda value: value['settings']['controlCenterKeepOpen'] is True)
        assert state['settings']['controlCenterLayout'] == 'split', state

        legacy.write_text(json.dumps({'version': 11, 'sizePercent': 80, 'dockEdge': 'right'}))
        current.write_text(' ' * (256 * 1024 + 1))
        state = run_shell(lambda value: value['settings']['sizePercent'] == 100)
        assert state['settings']['dockEdge'] == 'bottom', state
        assert 'settings read failed: too-large' in log_path.read_text()
        assert current.stat().st_size == 256 * 1024 + 1, 'An unreadable current profile was overwritten'
        assert json.loads(legacy.read_text())['sizePercent'] == 80, 'Legacy fallback ran after a read error'
        def set_size():
            subprocess.run(['qs', 'ipc', '--path', str(config), 'call',
                            'store', 'setSize', '120'],
                           env=env, capture_output=True, text=True,
                           check=True, timeout=3)

        # A profile this build cannot apply is kept as well: an older version
        # outside the supported range must not be replaced by defaults.
        invalid = json.dumps({'version': 0, 'sizePercent': 125})
        current.write_text(invalid)
        state = run_shell(lambda value: value['settings']['sizePercent'] == 120,
                          action=set_size)
        assert state['settings']['sizePercent'] == 120, state
        assert current.read_text() == invalid, 'An unreadable profile was overwritten'
        assert 'could not be read' in log_path.read_text()

        # A profile from a newer build is kept untouched: this build uses
        # defaults and blocks its own saves so it cannot overwrite the file.
        newer = json.dumps({'version': 25, 'sizePercent': 125, 'dockEdge': 'left'})
        current.write_text(newer)
        state = run_shell(lambda value: value['settings']['sizePercent'] == 120,
                          action=set_size)
        assert state['settings']['dockEdge'] == 'bottom', state
        assert current.read_text() == newer, 'A newer profile was overwritten'
        assert 'newer than this build' in log_path.read_text()

        # Existing local profiles with a legacy path icon on one custom
        # container must keep all custom containers and pinned items, normalizing
        # only the incompatible icon to "folder" without touching the other.
        legacy_containers = [
            {
                'id': 'legacy_docs',
                'path': str(work),
                'title': 'Legacy Docs',
                'icon': '/tmp/legacy-icon.png',
                'layout': 'list',
                'sortMode': 'name',
                'browseSubfolders': False,
                'memoryMode': 'afterOpen',
                'hiddenEntries': ['secret.tmp'],
            },
            {
                'id': 'music_box',
                'path': str(work),
                'title': 'Music Box',
                'icon': 'folder-music',
                'layout': 'grid',
                'sortMode': 'size',
                'browseSubfolders': True,
                'memoryMode': 'none',
                'hiddenEntries': [],
            },
        ]
        legacy_pins = ['item:folder:legacy_docs', 'item:folder:music_box', 'item:trash']
        current.write_text(json.dumps({
            'version': 24,
            'pinnedIds': legacy_pins,
            'containers': legacy_containers,
            'edgeMargin': 10,
        }))
        def set_margin_18():
            subprocess.run(['qs', 'ipc', '--path', str(config), 'call',
                            'store', 'setEdgeMargin', '18'],
                           env=env, capture_output=True, text=True,
                           check=True, timeout=3)
        state = run_shell(lambda value: value['settings']['edgeMargin'] == 18
                          and json.loads(current.read_text()).get('edgeMargin') == 18,
                          action=set_margin_18)
        saved = json.loads(current.read_text())
        assert saved['pinnedIds'] == legacy_pins, saved
        assert [c['id'] for c in saved['containers']] == ['legacy_docs', 'music_box'], saved
        assert saved['containers'][0]['icon'] == 'folder', saved['containers'][0]
        assert saved['containers'][0]['layout'] == 'list', saved['containers'][0]
        assert saved['containers'][0]['sortMode'] == 'name', saved['containers'][0]
        assert saved['containers'][0]['browseSubfolders'] is False, saved['containers'][0]
        assert saved['containers'][0]['memoryMode'] == 'afterOpen', saved['containers'][0]
        assert saved['containers'][0]['hiddenEntries'] == ['secret.tmp'], saved['containers'][0]
        assert saved['containers'][1]['icon'] == 'folder-music', saved['containers'][1]
        # Second start reads the normalized file cleanly.
        restarted = run_shell(lambda value: value['settings']['edgeMargin'] == 18)
        assert [c['id'] for c in restarted['settings']['containers']] == ['legacy_docs', 'music_box']
        assert restarted['settings']['pinnedIds'] == legacy_pins

        print('Owned settings file: bounded read, legacy migration and newer-profile preservation passed')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
