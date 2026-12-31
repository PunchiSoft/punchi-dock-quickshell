#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise fallback notification ownership, protocol bounds, lock privacy, and history."""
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

SERVICE = 'org.freedesktop.Notifications'
PATH = '/org/freedesktop/Notifications'
SCREENSAVER_SERVICE = 'org.freedesktop.ScreenSaver'
SCREENSAVER_PATH = '/ScreenSaver'


class FakeScreenSaver(dbus.service.Object):
    def __init__(self, bus, locked=False, replace_existing=False, delay_event=None):
        self.locked = locked
        self.delay_event = delay_event
        self.owner = dbus.service.BusName(
            SCREENSAVER_SERVICE, bus,
            allow_replacement=True,
            replace_existing=replace_existing,
            do_not_queue=True)
        super().__init__(self.owner, SCREENSAVER_PATH)

    @dbus.service.method(SCREENSAVER_SERVICE, in_signature='', out_signature='b')
    def GetActive(self):
        event = self.delay_event
        if event is not None:
            event.wait(timeout=2.0)
        return dbus.Boolean(self.locked)

    @dbus.service.signal(SCREENSAVER_SERVICE, signature='b')
    def ActiveChanged(self, locked):
        self.locked = bool(locked)

    def retire(self):
        self.remove_from_connection()
        self.owner = None


class FakeExternalNotifications(dbus.service.Object):
    def __init__(self, bus, replace_existing=False, allow_replacement=True):
        self.owner = dbus.service.BusName(
            SERVICE, bus,
            allow_replacement=allow_replacement,
            replace_existing=replace_existing,
            do_not_queue=True)
        super().__init__(self.owner, PATH)

    def retire(self):
        self.remove_from_connection()
        self.owner = None


def ipc(config, method, *args):
    return subprocess.run(
        ['qs', 'ipc', '--path', str(config), 'call', 'fb', method, *args],
        capture_output=True, text=True, timeout=4)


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
    raise AssertionError(f'Fallback state did not settle: {last!r}')


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    loop = GLib.MainLoop()
    loop_thread = threading.Thread(target=loop.run, daemon=True)
    loop_thread.start()
    screensaver = FakeScreenSaver(bus, locked=True)
    ss_bus_3 = None
    external = None

    with tempfile.TemporaryDirectory(prefix='punchi-notif-fallback-') as directory:
        work = Path(directory)
        shell = work / 'shell.qml'
        shell.write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import Punchi.Kde as Native
ShellRoot {
    Native.NotificationFallbackServer {
        id: server
        enabled: false
        historyEnabled: false
        ownerState: "unknown"
        absenceSettled: false
        manualDndActive: false
    }
    IpcHandler {
        target: "fb"
        function state(): string {
            return JSON.stringify({
                enabled: server.enabled,
                historyEnabled: server.historyEnabled,
                ownerState: server.ownerState,
                absenceSettled: server.absenceSettled,
                owning: server.owning,
                inhibited: server.inhibited,
                screenLocked: server.screenLocked,
                liveCount: server.liveCount,
                historyCount: server.historyCount,
                unreadCount: server.unreadCount,
                attemptCount: server.attemptCount,
                rejectedCount: server.rejectedCount,
                lastError: server.lastError,
                popups: server.activePopups,
                history: server.history
            })
        }
        function configure(enabled: bool, historyEnabled: bool, ownerState: string, settled: bool): bool {
            server.ownerState = ownerState
            server.absenceSettled = settled
            server.historyEnabled = historyEnabled
            server.enabled = enabled
            return true
        }
        function watchLock(watch: bool): bool { server.watchLock = watch; return true }
        function setManualDnd(active: bool): bool { server.manualDndActive = active; return true }
        function dismiss(id: int): bool { server.dismissNotification(id); return true }
        function action(id: int, key: string): bool { server.invokeAction(id, key); return true }
        function hover(id: int, hovered: bool): bool { server.setPopupHovered(id, hovered); return true }
        function clearHovers(): bool { server.clearPopupHovers(); return true }
        function removeHistory(id: int): bool { server.removeHistoryItem(id); return true }
        function markRead(): bool { server.markHistoryRead(); return true }
        function clearHistory(): bool { server.clearHistory(); return true }
        function release(): bool { server.release(); return true }
    }
}
''')
        env = os.environ.copy()
        env['QT_QPA_PLATFORM'] = 'offscreen'
        env.pop('QT_QUICK_CONTROLS_STYLE', None)
        process = subprocess.Popen(['qs', '-p', str(shell), '--no-color'],
                                   env=env, stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, text=True)
        try:
            # 1. Default-off keeps zero ownership and zero attempts.
            state = wait_for(shell, lambda s: s['enabled'] is False)
            assert state['owning'] is False and state['attemptCount'] == 0, state
            assert state['screenLocked'] is True, state
            assert not bus.name_has_owner(SERVICE)

            # Audio-only lock monitoring must not acquire the notification bus name.
            ipc(shell, 'watchLock', 'true')
            screensaver.ActiveChanged(False)
            state = wait_for(shell, lambda s: not s['screenLocked'])
            assert not state['enabled'] and not state['owning'] and state['attemptCount'] == 0
            assert not bus.name_has_owner(SERVICE)
            screensaver.ActiveChanged(True)
            wait_for(shell, lambda s: s['screenLocked'])
            ipc(shell, 'watchLock', 'false')

            # 2. Existing external owner is never displaced.
            external = FakeExternalNotifications(bus, allow_replacement=True)
            ipc(shell, 'configure', 'true', 'false', 'present', 'false')
            time.sleep(0.15)
            state = read_state(shell)
            assert state['owning'] is False and state['attemptCount'] == 0, state
            external.retire()
            external = None

            # 3. Settled absence triggers exactly one non-queued acquisition attempt.
            ipc(shell, 'configure', 'true', 'false', 'absent', 'true')
            state = wait_for(shell, lambda s: s['owning'] is True)
            assert state['attemptCount'] == 1, state
            # Duplicate settled absence does not trigger another attempt.
            ipc(shell, 'configure', 'true', 'false', 'absent', 'true')
            time.sleep(0.1)
            assert read_state(shell)['attemptCount'] == 1
            assert bus.name_has_owner(SERVICE)

            # Connect client proxy to fallback server.
            proxy = bus.get_object(SERVICE, PATH)
            iface = dbus.Interface(proxy, SERVICE)
            props = dbus.Interface(proxy, 'org.freedesktop.DBus.Properties')

            # Server info & capabilities (without persistence while history disabled).
            name, vendor, version, spec = iface.GetServerInformation()
            assert (str(name), str(vendor), str(spec)) == ('Punchi Dock Quickshell', 'PunchiSoft', '1.2')
            caps = [str(c) for c in iface.GetCapabilities()]
            assert 'body' in caps and 'actions' in caps and 'persistence' not in caps, caps
            introspect = dbus.Interface(proxy, 'org.freedesktop.DBus.Introspectable').Introspect()
            assert 'name="ActivationToken"' in introspect, introspect

            # 4. Fail-closed lock privacy: while locked, popups stay hidden.
            nid = int(iface.Notify('TestApp', 0, '', 'Secret', 'Hidden body',
                                   ['open', 'Open'], {'urgency': 1}, 0))
            assert nid > 0
            state = wait_for(shell, lambda s: s['liveCount'] == 1)
            assert state['screenLocked'] is True, state
            assert state['popups'] == [], state

            # Unlock reveals up to 3 popups (plain text, actions included).
            screensaver.ActiveChanged(False)
            state = wait_for(shell, lambda s: s['screenLocked'] is False and len(s['popups']) == 1)
            assert state['popups'][0]['summary'] == 'Secret', state['popups']
            assert len(state['popups'][0]['actions']) == 1

            # Default action deduplication & appIcon sanitization.
            did = int(iface.Notify('SELinuxTest', 0, 'dialog-warning', 'Action Test', 'Body',
                                   ['dismiss', 'Dismiss', 'show', 'Show', 'default', 'Show'], {}, 0))
            state = wait_for(shell, lambda s: any(p['id'] == did for p in s['popups']))
            dp = [p for p in state['popups'] if p['id'] == did][0]
            assert dp['hasDefaultAction'] is True, dp
            assert [a['key'] for a in dp['actions']] == ['dismiss', 'show'], dp
            assert dp['appIcon'] == 'dialog-warning' and dp['appIconIsFile'] is False, dp
            iface.CloseNotification(did)

            # Lone labeled default action is not duplicated into actions;
            # settings is extracted (first match wins) and survives expiry.
            def_id = int(iface.Notify('DefaultOnly', 0, '', 'Title', 'Body',
                                      ['default', 'Open'], {}, 5000))
            state = wait_for(shell, lambda s: any(p['id'] == def_id for p in s['popups']))
            def_p = [p for p in state['popups'] if p['id'] == def_id][0]
            assert def_p['hasDefaultAction'] is True and def_p['defaultActionLabel'] == 'Open', def_p
            assert def_p['actions'] == [], def_p
            assert def_p['timeoutTotalMs'] == 5000 and def_p['expiresAtMs'] > 0, def_p
            iface.CloseNotification(def_id)

            set_id = int(iface.Notify('SettingsApp', 0, '', 'Prefs', 'Body',
                                      ['settings', 'Configure', 'settings', 'Dup'], {}, 1000))
            state = wait_for(shell, lambda s: any(p['id'] == set_id for p in s['popups']))
            set_p = [p for p in state['popups'] if p['id'] == set_id][0]
            assert set_p['hasConfigureAction'] is True and set_p['configureActionLabel'] == 'Configure', set_p
            assert set_p['actions'] == [], set_p
            # Hover pause survives replacesId and clears cleanly on clearHovers.
            ipc(shell, 'hover', str(set_id), 'true')
            state = wait_for(shell, lambda s: any(p['id'] == set_id and p['hoverPaused'] for p in s['popups']))
            rep_id = int(iface.Notify('SettingsApp', set_id, '', 'Prefs Updated', 'Body',
                                      ['settings', 'Configure'], {}, 1200))
            assert rep_id == set_id
            state = wait_for(shell, lambda s: any(
                p['id'] == set_id and p['summary'] == 'Prefs Updated' and p['hoverPaused'] for p in s['popups']))
            rep_p = [p for p in state['popups'] if p['id'] == set_id][0]
            assert rep_p['expiresAtMs'] == 0 and rep_p['pausedRemainingMs'] == 1200, rep_p
            ipc(shell, 'clearHovers')
            state = wait_for(shell, lambda s: any(
                p['id'] == set_id and not p['hoverPaused'] and p['expiresAtMs'] > 0 for p in s['popups']))
            iface.CloseNotification(set_id)

            for hostile in ['http://evil.example/a.svg', 'data:image/svg+xml,<svg/>', '/etc/passwd', '../secret.png', 'foo/bar']:
                bid = int(iface.Notify('HostileApp', 0, hostile, 'Bad Icon', 'Body', [], {}, 0))
                state = wait_for(shell, lambda s: any(p['id'] == bid for p in s['popups']))
                bp = [p for p in state['popups'] if p['id'] == bid][0]
                assert bp['appIcon'] == '' and bp['appIconIsFile'] is False, (hostile, bp)
                iface.CloseNotification(bid)

            real_svg = Path('/usr/share/icons/hicolor/scalable/apps/setroubleshoot_icon.svg')
            if real_svg.exists():
                rid = int(iface.Notify('setroubleshoot', 0, str(real_svg), 'Local SVG', 'Body', [], {}, 0))
                state = wait_for(shell, lambda s: any(p['id'] == rid for p in s['popups']))
                rp = [p for p in state['popups'] if p['id'] == rid][0]
                assert rp['appIcon'].startswith('file:///') and rp['appIconIsFile'] is True, rp
                iface.CloseNotification(rid)

            # Atomic replacement reuses ID and updates content in place.
            nid2 = int(iface.Notify('TestApp', nid, '', 'Updated', 'Body 2', [], {}, 0))
            assert nid2 == nid
            state = wait_for(shell, lambda s: s['popups'][0]['summary'] == 'Updated')
            assert state['liveCount'] == 1

            # 5. Live queue cap: 32 max live items, excess rejected with LimitsExceeded.
            for i in range(31):
                iface.Notify('TestApp', 0, '', f'Msg {i}', 'body', [], {}, 0)
            state = wait_for(shell, lambda s: s['liveCount'] == 32)
            assert len(state['popups']) == 3, len(state['popups'])
            try:
                iface.Notify('TestApp', 0, '', 'Overflow', 'body', [], {}, 0)
                raise AssertionError('Expected LimitsExceeded on 33rd live notification')
            except dbus.exceptions.DBusException as err:
                assert 'LimitsExceeded' in err.get_dbus_name(), err.get_dbus_name()
            state = wait_for(shell, lambda s: s['rejectedCount'] == 1)
            assert state['liveCount'] == 32

            # Close & dismiss shrink live count cleanly.
            iface.CloseNotification(nid)
            state = wait_for(shell, lambda s: s['liveCount'] == 31)

            # 6. KDE Inhibit/UnInhibit enforces caller ownership (A03) and drops
            # only the disconnected caller's cookies.
            client_a = dbus.SessionBus(private=True)
            client_b = dbus.SessionBus(private=True)
            client_a.set_exit_on_disconnect(False)
            client_b.set_exit_on_disconnect(False)
            try:
                a_iface = dbus.Interface(client_a.get_object(SERVICE, PATH), SERVICE)
                b_iface = dbus.Interface(client_b.get_object(SERVICE, PATH), SERVICE)
                cookie_a = int(a_iface.Inhibit('app.a', 'meeting', {}))
                assert cookie_a > 0
                state = wait_for(shell, lambda s: s['inhibited'] is True and s['popups'] == [])
                assert bool(props.Get(SERVICE, 'Inhibited')) is True
                # Another caller cannot clear client A's cookie.
                b_iface.UnInhibit(cookie_a)
                time.sleep(0.1)
                assert read_state(shell)['inhibited'] is True
                # Unknown cookie is ignored.
                a_iface.UnInhibit(999999)
                time.sleep(0.05)
                assert read_state(shell)['inhibited'] is True
                # Two cookies from the same caller stay inhibited until both clear.
                cookie_a2 = int(a_iface.Inhibit('app.a', 'recording', {}))
                a_iface.UnInhibit(cookie_a)
                time.sleep(0.05)
                assert read_state(shell)['inhibited'] is True
                # Repeating an already-released cookie is ignored.
                a_iface.UnInhibit(cookie_a)
                time.sleep(0.05)
                assert read_state(shell)['inhibited'] is True
                # Disconnecting client A leaves client B's cookie intact.
                cookie_b = int(b_iface.Inhibit('app.b', 'present', {}))
                assert cookie_b > 0
                client_a.close()
                client_a = None
                time.sleep(0.1)
                assert read_state(shell)['inhibited'] is True
                # Releasing client B's cookie restores popups.
                b_iface.UnInhibit(cookie_b)
                state = wait_for(shell, lambda s: s['inhibited'] is False and len(s['popups']) == 3)
                assert bool(props.Get(SERVICE, 'Inhibited')) is False
            finally:
                if client_a is not None:
                    client_a.close()
                client_b.close()

            # 7. Optional in-memory history capped at 50, replacesId deduplication,
            # single removal preserving live items, unreadCount semantics, and clear on lock.
            ipc(shell, 'configure', 'true', 'true', 'absent', 'true')
            state = wait_for(shell, lambda s: s['historyEnabled'] is True)
            caps = [str(c) for c in iface.GetCapabilities()]
            assert 'persistence' in caps, caps
            # Atomic replacement updates history in place without duplicating or double-counting unread.
            rep_id = int(iface.Notify('RepApp', 0, '', 'Step 1', 'First', [], {}, 0))
            state = wait_for(shell, lambda s: s['historyCount'] == 1 and s['unreadCount'] == 1)
            rep_id2 = int(iface.Notify('RepApp', rep_id, '', 'Step 2', 'Second', [], {}, 0))
            assert rep_id2 == rep_id
            state = wait_for(shell, lambda s: s['history'][0]['summary'] == 'Step 2')
            assert state['historyCount'] == 1 and state['unreadCount'] == 1, state
            # Removing one history item keeps the live popup intact and decrements unread.
            ipc(shell, 'removeHistory', str(rep_id))
            state = wait_for(shell, lambda s: s['historyCount'] == 0 and s['unreadCount'] == 0)
            assert state['liveCount'] >= 1, state
            iface.CloseNotification(rep_id)
            # Filling beyond 50 caps history and unreadCount at 50, newest first.
            for i in range(60):
                hid = int(iface.Notify('HistApp', 0, '', f'Hist {i}', 'b', [], {}, 0))
                iface.CloseNotification(hid)
            state = wait_for(shell, lambda s: s['historyCount'] == 50)
            assert state['history'][0]['summary'] == 'Hist 59', state['history'][0]
            assert state['unreadCount'] == 50, state
            # markHistoryRead resets unreadCount without clearing history.
            ipc(shell, 'markRead')
            state = wait_for(shell, lambda s: s['unreadCount'] == 0)
            assert state['historyCount'] == 50, state
            # Replacing a read entry does not re-increment unreadCount.
            live_read = int(iface.Notify('ReadApp', 0, '', 'Initial', 'b', [], {}, 0))
            wait_for(shell, lambda s: s['unreadCount'] == 1)
            ipc(shell, 'markRead')
            wait_for(shell, lambda s: s['unreadCount'] == 0)
            iface.Notify('ReadApp', live_read, '', 'Edited', 'b2', [], {}, 0)
            state = wait_for(shell, lambda s: s['history'][0]['summary'] == 'Edited')
            assert state['unreadCount'] == 0, state
            iface.CloseNotification(live_read)
            # A07a: Replacing an older entry updates in place without jumping to the top
            # and preserves its unread/read state.
            state = read_state(shell)
            for popup in state['popups'][:2]:
                iface.CloseNotification(popup['id'])
            wait_for(shell, lambda s: s['liveCount'] <= 30)
            ipc(shell, 'clearHistory')
            wait_for(shell, lambda s: s['historyCount'] == 0)
            ord_a = int(iface.Notify('OrdApp', 0, '', 'Order A', 'body a', [], {}, 0))
            ord_b = int(iface.Notify('OrdApp', 0, '', 'Order B', 'body b', [], {}, 0))
            state = wait_for(shell, lambda s: s['historyCount'] == 2)
            assert [h['summary'] for h in state['history']] == ['Order B', 'Order A'], state['history']
            assert state['unreadCount'] == 2, state
            iface.Notify('OrdApp', ord_a, '', 'Order A2', 'body a2', [], {}, 0)
            state = wait_for(shell, lambda s: any(h['summary'] == 'Order A2' for h in s['history']))
            assert [h['summary'] for h in state['history']] == ['Order B', 'Order A2'], state['history']
            assert state['unreadCount'] == 2, state
            ipc(shell, 'markRead')
            wait_for(shell, lambda s: s['unreadCount'] == 0)
            iface.Notify('OrdApp', ord_a, '', 'Order A3', 'body a3', [], {}, 0)
            state = wait_for(shell, lambda s: any(h['summary'] == 'Order A3' for h in s['history']))
            assert [h['summary'] for h in state['history']] == ['Order B', 'Order A3'], state['history']
            assert state['unreadCount'] == 0, state
            iface.CloseNotification(ord_a)
            iface.CloseNotification(ord_b)
            # Desktop-entry sanitization, history metadata, and isLive transitions.
            for popup in read_state(shell)['popups'][:2]:
                iface.CloseNotification(popup['id'])
            wait_for(shell, lambda s: s['liveCount'] <= 30)
            ipc(shell, 'clearHistory')
            wait_for(shell, lambda s: s['historyCount'] == 0)
            valid_de_id = int(iface.Notify(
                'Firefox', 0, 'firefox', 'Open tab', 'Click me',
                ['default', 'Open'], {'desktop-entry': 'org.mozilla.firefox.desktop'}, 0))
            state = wait_for(shell, lambda s: any(h['id'] == valid_de_id for h in s['history']))
            h_entry = [h for h in state['history'] if h['id'] == valid_de_id][0]
            assert h_entry['desktopEntry'] == 'org.mozilla.firefox', h_entry
            assert h_entry['hasDefaultAction'] is True, h_entry
            assert h_entry['isLive'] is True and h_entry['canActivate'] is True, h_entry
            assert h_entry['urgency'] == 1, h_entry
            # Critical urgency is preserved in history and updated on replacesId.
            crit_id = int(iface.Notify(
                'Firefox', valid_de_id, 'firefox', 'Urgent alert', 'Now critical',
                ['default', 'Open'], {'desktop-entry': 'org.mozilla.firefox.desktop', 'urgency': 2}, 0))
            assert crit_id == valid_de_id
            state = wait_for(shell, lambda s: any(
                h['id'] == valid_de_id and h['urgency'] == 2 for h in s['history']))
            h_crit = [h for h in state['history'] if h['id'] == valid_de_id][0]
            assert h_crit['urgency'] == 2, h_crit
            p_entry = [p for p in state['popups'] if p['id'] == valid_de_id][0]
            assert p_entry['desktopEntry'] == 'org.mozilla.firefox', p_entry
            assert p_entry['canActivate'] is True and p_entry['resident'] is False, p_entry
            iface.CloseNotification(valid_de_id)
            state = wait_for(shell, lambda s: any(h['id'] == valid_de_id and h['isLive'] is False for h in s['history']))
            h_expired = [h for h in state['history'] if h['id'] == valid_de_id][0]
            assert h_expired['canActivate'] is True, h_expired
            for hostile_de in ['../evil', 'a/b', 'http://evil.example', 'bad entry', 'a' * 129, 123]:
                bad_de_id = int(iface.Notify(
                    'BadDE', 0, '', 'Hostile DE', 'Body', [],
                    {'desktop-entry': hostile_de}, 0))
                state = wait_for(shell, lambda s: any(h['id'] == bad_de_id for h in s['history']))
                bad_h = [h for h in state['history'] if h['id'] == bad_de_id][0]
                assert bad_h['desktopEntry'] == '' and bad_h['canActivate'] is False, (hostile_de, bad_h)
                iface.CloseNotification(bad_de_id)
            # 7c. Plasma-parity expiry: actionable non-transient notifications
            # leave activePopups on timeout while staying live in history so
            # clicking them later can still invoke their default action.
            exp_action_id = int(iface.Notify(
                'Discover', 0, 'plasmadiscover', 'Updates ready', 'Body',
                ['default', 'Open'], {'desktop-entry': 'org.kde.discover.notifier'}, 1000))
            exp_transient_id = int(iface.Notify(
                'TransientApp', 0, '', 'Ephemeral', 'Body',
                ['default', 'Open'], {'transient': True}, 1000))
            wait_for(shell, lambda s: any(p['id'] == exp_action_id for p in s['popups']))
            state = wait_for(shell, lambda s: not any(
                p['id'] in (exp_action_id, exp_transient_id) for p in s['popups']), 4.0)
            hist_action = [h for h in state['history'] if h['id'] == exp_action_id][0]
            hist_transient = [h for h in state['history'] if h['id'] == exp_transient_id][0]
            assert hist_action['isLive'] is True and hist_action['canActivate'] is True, hist_action
            assert hist_transient['isLive'] is False, hist_transient
            iface.CloseNotification(exp_action_id)
            # Lock clears both history and unreadCount.
            screensaver.ActiveChanged(True)
            state = wait_for(shell, lambda s: s['screenLocked'] is True and s['historyCount'] == 0)
            assert state['unreadCount'] == 0 and state['popups'] == [], state

            # 7b. A01: ScreenSaver handover with delayed GetActive must fail closed
            # immediately (0 popups, 0 history, 0 unread) before the reply arrives.
            screensaver.ActiveChanged(False)
            state = wait_for(shell, lambda s: s['screenLocked'] is False)
            # Make room under the 32-live-item cap left from step 5.
            for popup in state['popups'][:2]:
                iface.CloseNotification(popup['id'])
            wait_for(shell, lambda s: s['liveCount'] <= 30)
            h_id = int(iface.Notify('LockApp', 0, '', 'Visible A', 'Body A', [], {}, 0))
            h_id2 = int(iface.Notify('LockApp', 0, '', 'Visible B', 'Body B', [], {}, 0))
            state = wait_for(shell, lambda s: s['historyCount'] == 2 and s['unreadCount'] == 2 and len(s['popups']) >= 2)

            ss_bus_2 = dbus.SessionBus(private=True)
            ss_bus_2.set_exit_on_disconnect(False)
            ss_2 = None
            gate = threading.Event()
            try:
                ss_2 = FakeScreenSaver(ss_bus_2, locked=False, replace_existing=True, delay_event=gate)
                # While GetActive is blocked, fallback must be locked with history cleared.
                state = wait_for(shell, lambda s: s['screenLocked'] is True)
                assert state['popups'] == [] and state['historyCount'] == 0 and state['unreadCount'] == 0, state
                # Releasing the new owner's unlocked confirmation unlocks cleanly.
                gate.set()
                state = wait_for(shell, lambda s: s['screenLocked'] is False)
                # Direct owner loss without substitute locks immediately.
                ss_2.retire()
                ss_2 = None
                state = wait_for(shell, lambda s: s['screenLocked'] is True and s['popups'] == [])
            finally:
                gate.set()
                if ss_2 is not None:
                    ss_2.retire()
                ss_bus_2.close()
            iface.CloseNotification(h_id)
            iface.CloseNotification(h_id2)
            # Re-register a clean ScreenSaver on a fresh private bus for subsequent steps.
            screensaver.retire()
            ss_bus_3 = dbus.SessionBus(private=True)
            ss_bus_3.set_exit_on_disconnect(False)
            screensaver = FakeScreenSaver(ss_bus_3, locked=True, replace_existing=True)
            wait_for(shell, lambda s: s['screenLocked'] is True)

            # 8. Handover to another daemon releases ownership without reclaiming.
            external_bus = dbus.SessionBus(private=True)
            external_bus.set_exit_on_disconnect(False)
            new_owner = None
            try:
                new_owner = FakeExternalNotifications(external_bus, replace_existing=True, allow_replacement=True)
                state = wait_for(shell, lambda s: s['owning'] is False)
                assert state['liveCount'] == 0 and state['historyCount'] == 0, state
                assert external_bus.name_has_owner(SERVICE)
            finally:
                if new_owner is not None:
                    new_owner.retire()
                    new_owner = None
                external_bus.close()

            # 9. Re-enable cleanly on fresh episode, then explicit disable releases bus name.
            ipc(shell, 'configure', 'true', 'false', 'present', 'false')
            wait_for(shell, lambda s: s['ownerState'] == 'present')
            ipc(shell, 'configure', 'true', 'false', 'absent', 'true')
            state = wait_for(shell, lambda s: s['owning'] is True)
            ipc(shell, 'configure', 'false', 'false', 'absent', 'true')
            state = wait_for(shell, lambda s: s['owning'] is False)
            time.sleep(0.15)
            assert not bus.name_has_owner(SERVICE), 'Fallback must release bus name on opt-out'

            # 10. Real wired regression: NotificationStateControl + NotificationFallbackServer
            # sharing the same session bus must NOT self-release or unregister the object
            # when the observer reports ownerState="present" for our own unique bus name.
            wired_shell = work / 'wired.qml'
            wired_shell.write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import Punchi.Kde as Native
ShellRoot {
    Native.NotificationStateControl {
        id: observer
        monitoring: true
        absenceSettleMs: 150
    }
    Native.NotificationFallbackServer {
        id: fallback
        enabled: true
        ownerState: observer.ownerState
        absenceSettled: observer.absenceSettled
        manualDndActive: observer.manualActive
    }
    IpcHandler {
        target: "fb"
        function state(): string {
            return JSON.stringify({
                owning: fallback.owning,
                screenLocked: fallback.screenLocked,
                ownerState: observer.ownerState,
                absenceSettled: observer.absenceSettled,
                observerValid: observer.valid,
                observerInhibited: observer.inhibited,
                liveCount: fallback.liveCount,
                attemptCount: fallback.attemptCount,
                popups: fallback.activePopups
            })
        }
        function disable(): bool { fallback.enabled = false; return true }
    }
}
''')
            wired_proc = subprocess.Popen(['qs', '-p', str(wired_shell), '--no-color'],
                                          env=env, stdout=subprocess.PIPE,
                                          stderr=subprocess.STDOUT, text=True)
            try:
                screensaver.ActiveChanged(False)
                state = wait_for(wired_shell, lambda s: s['owning'] is True and s['ownerState'] == 'present')
                screensaver.ActiveChanged(False)
                time.sleep(0.3)
                state = read_state(wired_shell)
                assert state['owning'] is True, f'Fallback self-released on own owner event: {state!r}'
                assert state['attemptCount'] == 1, state
                w_proxy = bus.get_object(SERVICE, PATH)
                w_iface = dbus.Interface(w_proxy, SERVICE)
                wid = int(w_iface.Notify('WiredTest', 0, '', 'Hello', 'Live body', [], {}, 0))
                assert wid > 0
                state = wait_for(wired_shell, lambda s: s['liveCount'] == 1 and len(s['popups']) == 1)
                assert state['popups'][0]['summary'] == 'Hello', state['popups']
                assert state['observerValid'] is True, state
                assert state['observerInhibited'] is False, state
                w_iface.CloseNotification(wid)
                ipc(wired_shell, 'disable')
                wait_for(wired_shell, lambda s: s['owning'] is False)
                time.sleep(0.15)
                assert not bus.name_has_owner(SERVICE), 'Wired fallback must release bus name on disable'
            finally:
                wired_proc.terminate()
                try:
                    wired_proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    wired_proc.kill()
                    wired_proc.wait()

            print('Notification fallback ownership, handover, bounds, lock privacy, KDE Inhibit, history, and wired self-owner test: passed')
        finally:
            process.terminate()
            try:
                process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
            if external is not None:
                external.retire()
            screensaver.retire()
            if ss_bus_3 is not None:
                ss_bus_3.close()
            loop.quit()
            loop_thread.join(3)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
