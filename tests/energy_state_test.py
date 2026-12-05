#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise EnergyControl and PunchiEnergyService against isolated private buses."""
import gc
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

SOLID_SERVICE = 'org.kde.Solid.PowerManagement'
SOLID_PATH = '/org/kde/Solid/PowerManagement'
POWER_PROFILE_PATH = '/org/kde/Solid/PowerManagement/Actions/PowerProfile'
POWER_PROFILE_IFACE = 'org.kde.Solid.PowerManagement.Actions.PowerProfile'
HANDLE_BUTTON_PATH = '/org/kde/Solid/PowerManagement/Actions/HandleButtonEvents'
HANDLE_BUTTON_IFACE = 'org.kde.Solid.PowerManagement.Actions.HandleButtonEvents'
POLICY_AGENT_PATH = '/org/kde/Solid/PowerManagement/PolicyAgent'
POLICY_AGENT_IFACE = 'org.kde.Solid.PowerManagement.PolicyAgent'
FDO_POWER_PATH = '/org/freedesktop/PowerManagement'
FDO_POWER_IFACE = 'org.freedesktop.PowerManagement'
FDO_INHIBIT_SERVICE = 'org.freedesktop.PowerManagement.Inhibit'
FDO_INHIBIT_PATH = '/org/freedesktop/PowerManagement/Inhibit'
FDO_INHIBIT_IFACE = 'org.freedesktop.PowerManagement.Inhibit'
SCREENSAVER_SERVICE = 'org.freedesktop.ScreenSaver'
SCREENSAVER_PATH = '/ScreenSaver'
SCREENSAVER_IFACE = 'org.freedesktop.ScreenSaver'

UPOWER_SERVICE = 'org.freedesktop.UPower'
UPOWER_PATH = '/org/freedesktop/UPower'
UPOWER_DEVICE_IFACE = 'org.freedesktop.UPower.Device'
PPD_SERVICE = 'org.freedesktop.UPower.PowerProfiles'
PPD_PATH = '/org/freedesktop/UPower/PowerProfiles'
PROPS_IFACE = 'org.freedesktop.DBus.Properties'


class FakePowerDevil:
    def __init__(self, bus):
        self.bus = bus
        self.owner = dbus.service.BusName(SOLID_SERVICE, bus)
        self.fdo_inhibit_owner = dbus.service.BusName(FDO_INHIBIT_SERVICE, bus)
        self.root = _SolidRoot(self.owner, self)
        self.profile = _PowerProfile(self.owner, self)
        self.buttons = _HandleButtonEvents(self.owner, self)
        self.policy = _PolicyAgent(self.owner, self)
        self.fdo_power = _FdoPower(self.owner, self)
        self.fdo_inhibit = _FdoInhibit(self.fdo_inhibit_owner, self)

        self.choices = ['power-saver', 'balanced', 'performance']
        self.current_profile = 'balanced'
        self.configured_profile = ''
        self.inhibited_reason = ''
        self.degraded_reason = ''
        self.holds = []
        self.start_threshold = 0
        self.stop_threshold = 100
        self.conservation = False
        self.remaining_msec = 0
        self.lid_present = True
        self.triggers_lid_action = True
        self.power_save = False
        self.has_inhibit = False
        self.requested_inhibitions = []
        self.profile_write_mode = 'ok'  # ok | reject | mismatch
        self.sleep_inhibit_mode = 'ok'  # ok | reject
        self.sleep_cookies = {999: ('org.mozilla.firefox', 'Playing audio')}
        self.next_sleep_cookie = 100

    def retire(self):
        for obj in (self.root, self.profile, self.buttons, self.policy,
                    self.fdo_power, self.fdo_inhibit):
            obj.remove_from_connection()
            obj._name = None
        self.root = None
        self.profile = None
        self.buttons = None
        self.policy = None
        self.fdo_power = None
        self.fdo_inhibit = None
        if self.owner is not None:
            self.bus.release_name(SOLID_SERVICE)
            self.owner = None
        if self.fdo_inhibit_owner is not None:
            self.bus.release_name(FDO_INHIBIT_SERVICE)
            self.fdo_inhibit_owner = None


class _SolidRoot(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, SOLID_PATH)

    @dbus.service.method(SOLID_SERVICE, out_signature='i')
    def chargeStartThreshold(self):
        return dbus.Int32(self.p.start_threshold)

    @dbus.service.method(SOLID_SERVICE, out_signature='i')
    def chargeStopThreshold(self):
        return dbus.Int32(self.p.stop_threshold)

    @dbus.service.method(SOLID_SERVICE, out_signature='b')
    def isBatteryConservationModeEnabled(self):
        return dbus.Boolean(self.p.conservation)

    @dbus.service.method(SOLID_SERVICE, out_signature='t')
    def smoothedBatteryRemainingTime(self):
        return dbus.UInt64(self.p.remaining_msec)

    @dbus.service.method(SOLID_SERVICE, out_signature='b')
    def isLidPresent(self):
        return dbus.Boolean(self.p.lid_present)

    @dbus.service.signal(SOLID_SERVICE, signature='i')
    def chargeStopThresholdChanged(self, threshold):
        pass

    @dbus.service.signal(SOLID_SERVICE, signature='t')
    def smoothedBatteryRemainingTimeChanged(self, msec):
        pass


class _PowerProfile(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, POWER_PROFILE_PATH)

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='as')
    def profileChoices(self):
        return dbus.Array([dbus.String(x) for x in self.p.choices], signature='s')

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='s')
    def currentProfile(self):
        return dbus.String(self.p.current_profile)

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='s')
    def configuredProfile(self):
        return dbus.String(self.p.configured_profile)

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='s')
    def performanceInhibitedReason(self):
        return dbus.String(self.p.inhibited_reason)

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='s')
    def performanceDegradedReason(self):
        return dbus.String(self.p.degraded_reason)

    @dbus.service.method(POWER_PROFILE_IFACE, out_signature='aa{sv}')
    def profileHolds(self):
        return dbus.Array(self.p.holds, signature='a{sv}')

    @dbus.service.method(POWER_PROFILE_IFACE, in_signature='s')
    def setProfile(self, profile):
        if self.p.profile_write_mode == 'reject':
            raise dbus.exceptions.DBusException(
                'Not allowed', name='org.freedesktop.DBus.Error.AccessDenied')
        if self.p.profile_write_mode == 'mismatch':
            return
        self.p.current_profile = str(profile)
        self.currentProfileChanged(dbus.String(self.p.current_profile))

    @dbus.service.signal(POWER_PROFILE_IFACE, signature='s')
    def currentProfileChanged(self, profile):
        pass

    @dbus.service.signal(POWER_PROFILE_IFACE, signature='as')
    def profileChoicesChanged(self, choices):
        pass


class _HandleButtonEvents(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, HANDLE_BUTTON_PATH)

    @dbus.service.method(HANDLE_BUTTON_IFACE, out_signature='b')
    def triggersLidAction(self):
        return dbus.Boolean(self.p.triggers_lid_action)

    @dbus.service.signal(HANDLE_BUTTON_IFACE, signature='b')
    def triggersLidActionChanged(self, triggers):
        pass


class _PolicyAgent(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, POLICY_AGENT_PATH)

    @dbus.service.method(PROPS_IFACE, in_signature='ss', out_signature='v')
    def Get(self, iface, prop):
        if iface == POLICY_AGENT_IFACE and prop == 'RequestedInhibitions':
            return dbus.Array(self.p.requested_inhibitions, signature='(ssssu)')
        raise dbus.exceptions.DBusException('Unknown property')

    @dbus.service.signal(PROPS_IFACE, signature='sa{sv}as')
    def PropertiesChanged(self, iface, changed, invalidated):
        pass


class _FdoPower(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, FDO_POWER_PATH)

    @dbus.service.method(FDO_POWER_IFACE, out_signature='b')
    def GetPowerSaveStatus(self):
        return dbus.Boolean(self.p.power_save)

    @dbus.service.signal(FDO_POWER_IFACE, signature='b')
    def PowerSaveStatusChanged(self, on_battery):
        pass


class _FdoInhibit(dbus.service.Object):
    def __init__(self, owner, parent):
        self.p = parent
        super().__init__(owner, FDO_INHIBIT_PATH)

    @dbus.service.method(FDO_INHIBIT_IFACE, out_signature='b')
    def HasInhibit(self):
        return dbus.Boolean(self.p.has_inhibit or bool(self.p.sleep_cookies))

    @dbus.service.method(FDO_INHIBIT_IFACE, in_signature='ss', out_signature='u')
    def Inhibit(self, app_name, reason):
        if self.p.sleep_inhibit_mode == 'reject':
            raise dbus.exceptions.DBusException(
                'Sleep inhibit rejected', name='org.freedesktop.DBus.Error.AccessDenied')
        cookie = self.p.next_sleep_cookie
        self.p.next_sleep_cookie += 1
        self.p.sleep_cookies[cookie] = (str(app_name), str(reason))
        self.HasInhibitChanged(dbus.Boolean(True))
        return dbus.UInt32(cookie)

    @dbus.service.method(FDO_INHIBIT_IFACE, in_signature='u')
    def UnInhibit(self, cookie):
        self.p.sleep_cookies.pop(int(cookie), None)
        self.HasInhibitChanged(dbus.Boolean(self.p.has_inhibit or bool(self.p.sleep_cookies)))

    @dbus.service.signal(FDO_INHIBIT_IFACE, signature='b')
    def HasInhibitChanged(self, status):
        pass


class FakeScreenSaver(dbus.service.Object):
    def __init__(self, bus):
        self.bus = bus
        self.owner = dbus.service.BusName(SCREENSAVER_SERVICE, bus)
        self.inhibit_mode = 'ok'  # ok | reject
        self.cookies = {}
        self.next_cookie = 200
        super().__init__(self.owner, SCREENSAVER_PATH)

    @dbus.service.method(SCREENSAVER_IFACE, in_signature='ss', out_signature='u')
    def Inhibit(self, app_name, reason):
        if self.inhibit_mode == 'reject':
            raise dbus.exceptions.DBusException(
                'ScreenSaver inhibit rejected', name='org.freedesktop.DBus.Error.AccessDenied')
        cookie = self.next_cookie
        self.next_cookie += 1
        self.cookies[cookie] = (str(app_name), str(reason))
        return dbus.UInt32(cookie)

    @dbus.service.method(SCREENSAVER_IFACE, in_signature='u')
    def UnInhibit(self, cookie):
        self.cookies.pop(int(cookie), None)

    def retire(self):
        self.remove_from_connection()
        self._name = None
        if self.owner is not None:
            self.bus.release_name(SCREENSAVER_SERVICE)
            self.owner = None


class FakePpd(dbus.service.Object):
    def __init__(self, bus):
        self.bus = bus
        self.owner = dbus.service.BusName(PPD_SERVICE, bus)
        super().__init__(self.owner, PPD_PATH)

    def retire(self):
        self.remove_from_connection()
        self._name = None
        if self.owner is not None:
            self.bus.release_name(PPD_SERVICE)
            self.owner = None


class FakeUpowerDevice(dbus.service.Object):
    def __init__(self, owner, path, props):
        self.path = path
        self.props = props
        super().__init__(owner, path)

    @dbus.service.method(PROPS_IFACE, in_signature='s', out_signature='a{sv}')
    def GetAll(self, iface):
        return dbus.Dictionary(self.props, signature='sv')

    @dbus.service.signal(PROPS_IFACE, signature='sa{sv}as')
    def PropertiesChanged(self, iface, changed, invalidated):
        pass


class FakeUpower(dbus.service.Object):
    def __init__(self, bus):
        self.bus = bus
        self.owner = dbus.service.BusName(UPOWER_SERVICE, bus)
        self.on_battery = False
        self.lid_present = True
        self.devices = {}
        super().__init__(self.owner, UPOWER_PATH)

    def add_device(self, path, props):
        dev = FakeUpowerDevice(self.owner, path, props)
        self.devices[path] = dev
        self.DeviceAdded(dbus.ObjectPath(path))

    def remove_device(self, path):
        dev = self.devices.pop(path, None)
        if dev is not None:
            dev.remove_from_connection()
            self.DeviceRemoved(dbus.ObjectPath(path))

    @dbus.service.method(UPOWER_SERVICE, out_signature='ao')
    def EnumerateDevices(self):
        return dbus.Array([dbus.ObjectPath(p) for p in sorted(self.devices)], signature='o')

    @dbus.service.method(PROPS_IFACE, in_signature='s', out_signature='a{sv}')
    def GetAll(self, iface):
        return dbus.Dictionary({
            'OnBattery': dbus.Boolean(self.on_battery),
            'LidIsPresent': dbus.Boolean(self.lid_present),
        }, signature='sv')

    @dbus.service.signal(UPOWER_SERVICE, signature='o')
    def DeviceAdded(self, path):
        pass

    @dbus.service.signal(UPOWER_SERVICE, signature='o')
    def DeviceRemoved(self, path):
        pass

    @dbus.service.signal(PROPS_IFACE, signature='sa{sv}as')
    def PropertiesChanged(self, iface, changed, invalidated):
        pass

    def retire(self):
        for dev in list(self.devices.values()):
            dev.remove_from_connection()
            dev._name = None
        self.devices.clear()
        self.remove_from_connection()
        self._name = None
        if self.owner is not None:
            self.bus.release_name(UPOWER_SERVICE)
            self.owner = None


def ipc(config, method):
    return subprocess.run(['qs', 'ipc', '--path', str(config), 'call', 'energy', method],
                          capture_output=True, text=True, timeout=3)


def read_state(config):
    result = ipc(config, 'state')
    if result.returncode != 0:
        return None
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        return None


def wait_for(config, predicate, deadline=8):
    end = time.monotonic() + deadline
    last = None
    while time.monotonic() < end:
        last = read_state(config)
        if last is not None and predicate(last):
            return last
        time.sleep(0.04)
    raise AssertionError(f'Energy state did not settle: {last!r}')


def battery_props(percent=96.0, state=4, capacity=95.0, energy=54.7, energy_full=57.0):
    return {
        'Type': dbus.UInt32(2),
        'IsPresent': dbus.Boolean(True),
        'PowerSupply': dbus.Boolean(True),
        'Percentage': dbus.Double(percent),
        'State': dbus.UInt32(state),
        'Capacity': dbus.Double(capacity),
        'Energy': dbus.Double(energy),
        'EnergyFull': dbus.Double(energy_full),
        'BatteryLevel': dbus.UInt32(1),
        'Vendor': dbus.String('Vendor'),
        'Model': dbus.String('BAT1'),
        'TimeToEmpty': dbus.Int64(0),
        'TimeToFull': dbus.Int64(0),
    }


def main():
    root = Path(__file__).resolve().parents[1]
    DBusGMainLoop(set_as_default=True)
    with tempfile.TemporaryDirectory(prefix='punchi-energy-sysbus-') as sys_dir:
        sys_bus_proc = subprocess.Popen(
            ['dbus-daemon', '--session', '--nofork', '--print-address=1',
             f'--address=unix:tmpdir={sys_dir}'],
            stdout=subprocess.PIPE, text=True)
        sys_addr = sys_bus_proc.stdout.readline().strip()
        os.environ['DBUS_SYSTEM_BUS_ADDRESS'] = sys_addr

        session_bus = dbus.SessionBus()
        system_bus = dbus.bus.BusConnection(sys_addr)
        loop = GLib.MainLoop()
        loop_thread = threading.Thread(target=loop.run, daemon=True)
        loop_thread.start()

        pd = FakePowerDevil(session_bus)
        ss = FakeScreenSaver(session_bus)
        ppd = FakePpd(system_bus)
        upower = FakeUpower(system_bus)
        bat_path = '/org/freedesktop/UPower/devices/battery_BAT1'
        ac_path = '/org/freedesktop/UPower/devices/line_power_ACAD'
        upower.add_device(ac_path, {'Type': dbus.UInt32(1), 'Online': dbus.Boolean(True)})
        upower.add_device(bat_path, battery_props())

        with tempfile.TemporaryDirectory(prefix='punchi-energy-state-') as directory:
            work = Path(directory)
            shutil.copytree(root / 'adapters', work / 'adapters')
            shutil.copytree(root / 'services', work / 'services')
            shell = work / 'shell.qml'
            shell.write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import "adapters/kde"
import "services"
ShellRoot {
    property bool popupOpen: true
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
                activeProfileLabel: service.activeProfileLabel,
                profiles: service.profiles,
                profilePending: service.profilePending,
                profileError: service.profileError,
                hasBatteries: service.hasBatteries,
                hasCumulative: service.hasCumulative,
                pluggedIn: service.pluggedIn,
                percent: service.percent,
                percentKnown: service.percentKnown,
                chargeState: service.chargeState,
                chargeStateLabel: service.chargeStateLabel,
                healthPercent: service.healthPercent,
                healthKnown: service.healthKnown,
                healthText: service.healthText,
                chargeStopThreshold: service.chargeStopThreshold,
                hasChargeLimit: service.hasChargeLimit,
                inhibitsLidAction: service.inhibitsLidAction,
                hasAnyInhibition: service.hasAnyInhibition,
                manualInhibitionAvailable: service.manualInhibitionAvailable,
                manuallyInhibited: service.manuallyInhibited,
                manualInhibitionApplicationId: service.manualInhibitionApplicationId,
                inhibitionPending: service.inhibitionPending,
                inhibitionError: service.inhibitionError,
                activeExternalInhibitions: service.activeExternalInhibitions,
                popupOpen: popupOpen
            })
        }
        function setProfile(profile: string): bool {
            return service.setProfile(profile)
        }
        function setManualInhibition(inhibited: bool): bool {
            return service.setManualInhibition(inhibited)
        }
        function setPopupOpen(open: bool): bool {
            popupOpen = open
            return true
        }
        function setActive(enabled: bool): bool {
            adapter.active = enabled
            return true
        }
    }
}
''')
            env = os.environ.copy()
            env['QT_QPA_PLATFORM'] = 'offscreen'
            env['DBUS_SYSTEM_BUS_ADDRESS'] = sys_addr
            env.pop('QT_QUICK_CONTROLS_STYLE', None)
            process = subprocess.Popen(['qs', '-p', str(shell), '--no-color'],
                                       env=env, stdout=subprocess.PIPE,
                                       stderr=subprocess.STDOUT, text=True)
            try:
                state = wait_for(shell, lambda s: s['powerProfilesAvailable'] and s['batteriesAvailable'])
                assert state['activeProfile'] == 'balanced', state
                assert state['activeProfileValid'] is True, state
                assert state['activeProfileLabel'] == 'Balanced', state
                assert len(state['profiles']) == 3, state
                assert state['percent'] == 96, state
                assert state['healthPercent'] == 95, state
                assert state['healthKnown'] is True, state
                assert state['chargeState'] == 'fullyCharged', state
                assert state['inhibitsLidAction'] is False, state

                # Unknown active profile must become unavailable rather than fabricated.
                pd.current_profile = 'unknown-profile'
                pd.profile.currentProfileChanged(dbus.String('unknown-profile'))
                state = wait_for(shell, lambda s: not s['activeProfileValid'])
                assert state['activeProfileLabel'] == 'Unavailable', state

                # Restore profile and test missing battery health + AC->battery transition.
                pd.current_profile = 'power-saver'
                pd.profile.currentProfileChanged(dbus.String('power-saver'))
                upower.on_battery = True
                upower.PropertiesChanged(UPOWER_SERVICE, {'OnBattery': dbus.Boolean(True)}, [])
                bat = upower.devices[bat_path]
                bat.props = battery_props(percent=74.0, state=2, capacity=0.0)
                bat.PropertiesChanged(UPOWER_DEVICE_IFACE, bat.props, [])
                state = wait_for(shell, lambda s: s['activeProfile'] == 'power-saver'
                                 and not s['pluggedIn'] and not s['healthKnown'])
                assert state['chargeState'] == 'discharging', state
                assert state['healthText'] == 'Unavailable', state
                assert state['percent'] == 74, state

                # Charge-stop threshold at 80 with PendingCharge (5) at 79%.
                upower.on_battery = False
                upower.PropertiesChanged(UPOWER_SERVICE, {'OnBattery': dbus.Boolean(False)}, [])
                pd.stop_threshold = 80
                pd.root.chargeStopThresholdChanged(dbus.Int32(80))
                bat.props = battery_props(percent=79.0, state=5, capacity=95.0)
                bat.PropertiesChanged(UPOWER_DEVICE_IFACE, bat.props, [])
                state = wait_for(shell, lambda s: s['hasChargeLimit']
                                 and s['chargeState'] == 'fullyCharged')
                assert state['chargeStopThreshold'] == 80, state

                # Lid inhibition note flips reactively.
                pd.triggers_lid_action = False
                pd.buttons.triggersLidActionChanged(dbus.Boolean(False))
                state = wait_for(shell, lambda s: s['inhibitsLidAction'] is True)

                # Device removal -> no-battery desktop state.
                upower.remove_device(bat_path)
                state = wait_for(shell, lambda s: not s['hasBatteries'])
                assert state['hasCumulative'] is False, state
                assert state['percentKnown'] is False, state

                # Provider loss and restart recovery.
                pd.retire()
                pd = None
                state = wait_for(shell, lambda s: not s['powerDevilAvailable'])
                assert state['powerProfilesAvailable'] is False, state
                pd = FakePowerDevil(session_bus)
                upower.add_device(bat_path, battery_props(percent=88.0, state=1, capacity=93.0))
                state = wait_for(shell, lambda s: s['powerProfilesAvailable']
                                 and s['hasBatteries'] and s['percent'] == 88)
                assert state['chargeState'] == 'charging', state
                assert state['healthPercent'] == 93, state

                # 5.3 Profile write + native read-back, rejection and unconfirmed mismatch.
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setProfile', 'performance'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['profilePending']
                                 and s['activeProfile'] == 'performance')
                assert state['profileError'] == '', state

                pd.profile_write_mode = 'reject'
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setProfile', 'power-saver'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['profilePending']
                                 and s['profileError'] == 'rejected')
                assert state['activeProfile'] == 'performance', state

                pd.profile_write_mode = 'mismatch'
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setProfile', 'balanced'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['profilePending']
                                 and s['profileError'] == 'unconfirmed')
                assert state['activeProfile'] == 'performance', state
                pd.profile_write_mode = 'ok'

                # 5.3 Manual dual inhibition: partial failure rolls back sleep cookie.
                assert state['manualInhibitionAvailable'] is True, state
                assert state['hasAnyInhibition'] is True, state  # Firefox external cookie 999
                ss.inhibit_mode = 'reject'
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setManualInhibition', 'true'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['inhibitionPending']
                                 and s['inhibitionError'] == 'rejected')
                assert state['manuallyInhibited'] is False, state
                assert list(pd.sleep_cookies.keys()) == [999], pd.sleep_cookies
                assert ss.cookies == {}, ss.cookies

                # Dual lease acquire, popup close retains lease, explicit disable preserves external 999.
                ss.inhibit_mode = 'ok'
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setManualInhibition', 'true'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['inhibitionPending']
                                 and s['manuallyInhibited'] is True)
                assert len(pd.sleep_cookies) == 2 and 999 in pd.sleep_cookies, pd.sleep_cookies
                assert len(ss.cookies) == 1, ss.cookies
                assert state['manualInhibitionApplicationId'], state

                own_app_id = state['manualInhibitionApplicationId']
                pd.requested_inhibitions = [
                    ('sleep', own_app_id, 'Bloqueo manual traducido', 'block', dbus.UInt32(0x3)),
                    ('idle', own_app_id, 'Bloqueo manual traducido', 'block', dbus.UInt32(0x1)),
                    ('sleep', 'org.mozilla.firefox', 'Playing video', 'block', dbus.UInt32(0x3)),
                    ('idle', 'org.kde.okular', 'Presentation mode', 'block', dbus.UInt32(0x1)),
                    ('sleep', 'vlc', 'Inactive standby request', 'block', dbus.UInt32(0x2)),
                ]
                pd.policy.PropertiesChanged(POLICY_AGENT_IFACE, {}, ['RequestedInhibitions'])
                state = wait_for(shell, lambda s: len(s['activeExternalInhibitions']) == 2)
                assert state['activeExternalInhibitions'] == [
                    {'appName': 'org.mozilla.firefox', 'reason': 'Playing video', 'what': 'sleep'},
                    {'appName': 'org.kde.okular', 'reason': 'Presentation mode', 'what': 'screen'},
                ], state['activeExternalInhibitions']

                subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setPopupOpen', 'false'],
                    capture_output=True, text=True, timeout=3, check=True)
                state = wait_for(shell, lambda s: not s['popupOpen'])
                assert state['manuallyInhibited'] is True, state
                assert len(pd.sleep_cookies) == 2 and len(ss.cookies) == 1

                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setManualInhibition', 'false'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                pd.requested_inhibitions = [
                    ('sleep', 'org.mozilla.firefox', 'Playing video', 'block', dbus.UInt32(0x3)),
                    ('idle', 'org.kde.okular', 'Presentation mode', 'block', dbus.UInt32(0x1)),
                    ('sleep', 'vlc', 'Inactive standby request', 'block', dbus.UInt32(0x2)),
                ]
                pd.policy.PropertiesChanged(POLICY_AGENT_IFACE, {}, ['RequestedInhibitions'])
                state = wait_for(shell, lambda s: not s['inhibitionPending']
                                 and not s['manuallyInhibited'])
                assert list(pd.sleep_cookies.keys()) == [999], pd.sleep_cookies
                assert ss.cookies == {}, ss.cookies
                assert state['activeExternalInhibitions'] == [
                    {'appName': 'org.mozilla.firefox', 'reason': 'Playing video', 'what': 'sleep'},
                    {'appName': 'org.kde.okular', 'reason': 'Presentation mode', 'what': 'screen'},
                ], state['activeExternalInhibitions']

                # ScreenSaver loss releases surviving sleep cookie; recovery restores availability.
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setManualInhibition', 'true'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['inhibitionPending']
                                 and s['manuallyInhibited'] is True)
                ss.retire()
                ss = None
                state = wait_for(shell, lambda s: not s['manualInhibitionAvailable']
                                 and not s['manuallyInhibited'])
                assert list(pd.sleep_cookies.keys()) == [999], pd.sleep_cookies

                ss = FakeScreenSaver(session_bus)
                state = wait_for(shell, lambda s: s['manualInhibitionAvailable'] is True)

                # Disabling monitoring / shutdown releases owned cookies and keeps external 999.
                res = subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setManualInhibition', 'true'],
                    capture_output=True, text=True, timeout=3)
                assert res.returncode == 0 and res.stdout.strip() == 'true', res.stdout
                state = wait_for(shell, lambda s: not s['inhibitionPending']
                                 and s['manuallyInhibited'] is True)
                assert len(pd.sleep_cookies) == 2 and len(ss.cookies) == 1
                subprocess.run(
                    ['qs', 'ipc', '--path', str(shell), 'call', 'energy', 'setActive', 'false'],
                    capture_output=True, text=True, timeout=3, check=True)
                state = wait_for(shell, lambda s: not s['available'] and not s['manuallyInhibited'])
                assert list(pd.sleep_cookies.keys()) == [999], pd.sleep_cookies
                assert ss.cookies == {}, ss.cookies
                print('Energy read/write model, rejection and dual-lease teardown: passed')
            finally:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
                if pd is not None:
                    pd.retire()
                    pd = None
                if ss is not None:
                    ss.retire()
                    ss = None
                if ppd is not None:
                    ppd.retire()
                    ppd = None
                if upower is not None:
                    upower.retire()
                    upower = None
                gc.collect()
                loop.quit()
                loop_thread.join(3)
                sys_bus_proc.terminate()
                try:
                    sys_bus_proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    sys_bus_proc.kill()
                    sys_bus_proc.wait()
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
