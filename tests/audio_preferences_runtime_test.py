#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise Plasma audio preferences only in the runner's private XDG tree."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time


def main():
    config_home = Path(os.environ['XDG_CONFIG_HOME'])
    assert config_home.parent.name.startswith('punchi-shell-test-'), 'An isolated runner is required'
    settings = config_home / 'plasmaparc'
    settings.write_text('[General]\nVolumeOsd=true\nRaiseMaximumVolume=false\nAudioFeedback=true\n[Untouched]\nvalue=keep\n')
    with tempfile.TemporaryDirectory(prefix='punchi-audio-preferences-') as directory:
        config = Path(directory) / 'shell.qml'
        config.write_text('''//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Punchi.Kde as Native
ShellRoot {
    Native.AudioPreferences { id: preferences }
    Native.AudioPreferences { id: other }
    Native.AudioMixer { id: mixer }
    QtObject { id: foreignTarget; property int volume: 0; property bool muted: false }
    IpcHandler {
        target: "audio"
        function state(): string {
            return JSON.stringify({osd: preferences.osdVisible, boost: preferences.boostEnabled,
                writable: preferences.osdWritable, mixerAvailable: mixer.available,
                mixerError: mixer.lastError, outputs: mixer.outputs ? mixer.outputs.rowCount() : 0,
                normal: mixer.normalVolume})
        }
        function hideOsd(): bool { return preferences.setOsdVisible(false) }
        function boost(): bool { return preferences.setBoostEnabled(true) }
        function externalOsd(): bool { return other.setOsdVisible(true) }
        function refresh(): bool { preferences.refresh();return true }
        function rejectForeignTarget(): bool {
            return !mixer.setVolume(foreignTarget,65536) && !mixer.setMuted(foreignTarget,true)
                && !mixer.setDefault(foreignTarget)
        }
        function loadMixer(): bool { mixer.active=true;return true }
        function unloadMixer(): bool { mixer.active=false;return true }
    }
}''')
        process = subprocess.Popen(['qs', '-p', str(config), '--no-color'],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        def ipc(method):
            result = subprocess.run(['qs', 'ipc', '--path', str(config), 'call', 'audio', method],
                capture_output=True, text=True, timeout=3)
            assert result.returncode == 0, result.stderr
            return result.stdout.strip()
        def state_when(predicate):
            deadline = time.monotonic()+7
            last = None
            while time.monotonic()<deadline:
                try:
                    last = json.loads(ipc('state'))
                    if predicate(last): return last
                except (AssertionError, json.JSONDecodeError): pass
                time.sleep(0.04)
            raise AssertionError(f'Audio preferences did not settle: {last}')
        try:
            state_when(lambda state: state['osd'] and not state['boost'] and state['writable'])
            assert ipc('hideOsd') == 'true'
            state_when(lambda state: not state['osd'])
            assert ipc('boost') == 'true'
            state_when(lambda state: state['boost'])
            persisted = settings.read_text()
            assert 'VolumeOsd=false' in persisted and 'RaiseMaximumVolume=true' in persisted, persisted
            assert 'AudioFeedback=true' in persisted and 'value=keep' in persisted, persisted
            assert ipc('externalOsd') == 'true'
            state_when(lambda state: state['osd'])
            settings.write_text('[General]\nVolumeOsd[$i]=true\nAudioFeedback=true\n')
            ipc('refresh')
            state_when(lambda state: state['osd'] and not state['writable'])
            assert ipc('hideOsd') == 'false'
            assert 'VolumeOsd[$i]=true' in settings.read_text()
            ipc('loadMixer')
            state = state_when(lambda state: state['mixerAvailable'] or bool(state['mixerError']))
            if state['mixerAvailable']:
                assert state['normal'] > 0
                assert ipc('rejectForeignTarget') == 'true'
                print('Native KDE audio models loaded; no device write invoked')
            else:
                assert state['mixerError'] == 'native-audio-model-unavailable', state
                print('Optional KDE audio models unavailable; capability failure reported')
            ipc('unloadMixer')
            state_when(lambda state: not state['mixerAvailable'] and state['normal']==0)
        finally:
            process.terminate()
            try: output = process.communicate(timeout=3)[0]
            except subprocess.TimeoutExpired:
                process.kill();output=process.communicate(timeout=3)[0]
        assert not any(token in output for token in ('WARN', 'Warning:', 'ERROR', 'Error:')), output
    print('OSD/boost persistence, external updates, immutability and mixer teardown passed')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
