#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compare PunchiEnergyAdapter/Service read-only values against live KDE PowerDevil/UPower."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time


def ipc(config, method):
    return subprocess.run(['qs', 'ipc', '--path', str(config), 'call', 'energy', method],
                          capture_output=True, text=True, timeout=3)


def kde_profile():
    res = subprocess.run(
        ['busctl', '--user', 'call', 'org.kde.Solid.PowerManagement',
         '/org/kde/Solid/PowerManagement/Actions/PowerProfile',
         'org.kde.Solid.PowerManagement.Actions.PowerProfile', 'currentProfile'],
        capture_output=True, text=True, timeout=3)
    if res.returncode != 0:
        return None
    parts = res.stdout.strip().split('"', 2)
    return parts[1] if len(parts) >= 2 else None


def main():
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='punchi-energy-runtime-') as directory:
        work = Path(directory)
        shutil.copytree(root / 'adapters', work / 'adapters')
        shutil.copytree(root / 'services', work / 'services')
        config = work / 'shell.qml'
        config.write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "adapters/kde"
import "services"
ShellRoot {
    PunchiEnergyAdapter { id: adapter; active: true }
    PunchiEnergyService { id: service; provider: adapter }
    IpcHandler {
        target: "energy"
        function state(): string {
            return JSON.stringify({
                available: service.available,
                powerDevilAvailable: service.powerDevilAvailable,
                upowerAvailable: service.upowerAvailable,
                powerProfilesAvailable: service.powerProfilesAvailable,
                batteriesAvailable: service.batteriesAvailable,
                activeProfile: service.activeProfile,
                activeProfileValid: service.activeProfileValid,
                profiles: service.profiles,
                hasBatteries: service.hasBatteries,
                hasCumulative: service.hasCumulative,
                percent: service.percent,
                percentKnown: service.percentKnown,
                chargeState: service.chargeState,
                healthPercent: service.healthPercent,
                healthKnown: service.healthKnown,
                inhibitsLidAction: service.inhibitsLidAction
            })
        }
    }
}
''')
        env = os.environ.copy()
        env.pop('QT_QUICK_CONTROLS_STYLE', None)
        env['QT_NO_XDG_DESKTOP_PORTAL'] = '1'
        log_path = work / 'runtime.log'
        with log_path.open('w') as log:
            process = subprocess.Popen(['qs', '-p', str(config), '--no-color'],
                                       env=env, stdout=log, stderr=log)
            try:
                deadline = time.monotonic() + 8
                state = None
                while time.monotonic() < deadline:
                    result = ipc(config, 'state')
                    if result.returncode == 0:
                        try:
                            state = json.loads(result.stdout)
                        except json.JSONDecodeError:
                            state = None
                        if (state is not None and state['powerDevilAvailable']
                                and state['upowerAvailable'] and state['batteriesAvailable']):
                            break
                    if process.poll() is not None:
                        raise RuntimeError(log_path.read_text())
                    time.sleep(0.03)
                assert state is not None, log_path.read_text()
                assert state['powerDevilAvailable'] is True, state
                assert state['upowerAvailable'] is True, state
                assert state['batteriesAvailable'] is True, state
                live_profile = kde_profile()
                if live_profile is not None and state['powerProfilesAvailable']:
                    assert state['activeProfile'] == live_profile, (state, live_profile)
                print('Live KDE PowerDevil/UPower read-only energy comparison: passed')
            finally:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
