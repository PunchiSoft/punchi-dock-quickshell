#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify native clipboard delegation against an owned service on a private bus."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

SERVICE = 'org.kde.klipper'
INTERFACE = 'org.kde.klipper.klipper'


class FakeKlipper(dbus.service.Object):
    def __init__(self, bus):
        self.bus = bus
        self.calls = 0
        self.fail = False
        self.owner = dbus.service.BusName(SERVICE, bus)
        super().__init__(self.owner, '/klipper')

    @dbus.service.method(INTERFACE, in_signature='', out_signature='')
    def showKlipperPopupMenu(self):
        self.calls += 1
        if self.fail:
            raise dbus.exceptions.DBusException('Unavailable',
                name='org.freedesktop.DBus.Error.Failed')

    def retire(self):
        self.remove_from_connection()
        self.owner = None


def ipc(config, method):
    result = subprocess.run(['qs', 'ipc', '--path', str(config), 'call', 'clipboard', method],
                            capture_output=True, text=True, timeout=3)
    assert result.returncode == 0, result.stderr
    return result.stdout.strip()


def wait_for(config, predicate):
    deadline = time.monotonic() + 7
    last = None
    while time.monotonic() < deadline:
        try:
            last = json.loads(ipc(config, 'state'))
            if predicate(last):
                return last
        except (AssertionError, json.JSONDecodeError):
            pass
        time.sleep(0.04)
    raise AssertionError(f'Clipboard state did not settle: {last!r}')


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    # This test must never own the real session service.
    assert not bus.name_has_owner(SERVICE)
    loop = GLib.MainLoop()
    thread = threading.Thread(target=loop.run, daemon=True)
    thread.start()
    fake = None
    process = None
    try:
        with tempfile.TemporaryDirectory(prefix='punchi-clipboard-') as directory:
            config = Path(directory) / 'shell.qml'
            config.write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import Punchi.Kde as Native
ShellRoot {
    Native.ClipboardControl { id: clipboard; active: true }
    IpcHandler {
        target: "clipboard"
        function state(): string {
            return JSON.stringify({available: clipboard.available, error: clipboard.lastError})
        }
        function open(): bool { return clipboard.open() }
        function disable(): bool { clipboard.active = false; return true }
        function enable(): bool { clipboard.active = true; return true }
    }
}
''')
            env = os.environ.copy()
            env['QT_QPA_PLATFORM'] = 'offscreen'
            process = subprocess.Popen(['qs', '-p', str(config), '--no-color'], env=env,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            wait_for(config, lambda state: not state['available'])
            assert ipc(config, 'open') == 'false'
            fake = FakeKlipper(bus)
            wait_for(config, lambda state: state['available'])
            assert ipc(config, 'open') == 'true'
            wait_for(config, lambda state: fake.calls == 1)
            ipc(config, 'disable')
            wait_for(config, lambda state: not state['available'])
            assert ipc(config, 'open') == 'false'
            assert fake.calls == 1
            ipc(config, 'enable')
            wait_for(config, lambda state: state['available'])
            fake.fail = True
            assert ipc(config, 'open') == 'true'
            state = wait_for(config, lambda state: bool(state['error']))
            assert not state['available'], state
            assert fake.calls == 2
            fake.retire()
            fake = None
            wait_for(config, lambda state: not state["available"] and not state["error"])
            fake = FakeKlipper(bus)
            wait_for(config, lambda state: state['available'] and not state['error'])
            fake.retire()
            fake = None
            wait_for(config, lambda state: not state['available'])
            assert ipc(config, 'open') == 'false'
    finally:
        if process is not None:
            process.terminate()
            try:
                output = process.communicate(timeout=3)[0]
            except subprocess.TimeoutExpired:
                process.kill()
                output = process.communicate(timeout=3)[0]
        if fake is not None:
            fake.retire()
        loop.quit()
        thread.join(3)
    assert not thread.is_alive()
    assert not bus.name_has_owner(SERVICE)
    assert not any(token in output for token in ('WARN', 'Warning:', 'ERROR', 'Error:')), output
    print('Clipboard availability, native activation, disabled state, failure and owner recovery: passed')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
