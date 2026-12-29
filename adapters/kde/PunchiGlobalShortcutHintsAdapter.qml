// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Read-only adapter exposing configured Plasma global shortcut labels for
// compact-menu actions without registering or intercepting any keys.
QtObject {
    id: root
    property bool active: false
    readonly property Native.GlobalShortcutHints hints: Native.GlobalShortcutHints {
        active: root.active
    }
    readonly property string systemMonitor: root.hints.systemMonitorShortcut
    readonly property string suspend: root.hints.suspendShortcut
    readonly property string restart: root.hints.restartShortcut
    readonly property string shutdown: root.hints.shutdownShortcut
    readonly property string lock: root.hints.lockShortcut
    readonly property string logout: root.hints.logoutShortcut
    readonly property string powerProfile: root.hints.powerProfileShortcut
    readonly property bool providerAvailable: root.hints.providerAvailable
    readonly property var windowSwitcherMainShortcuts: root.hints.windowSwitcherMainShortcuts
    readonly property var windowSwitcherAlternativeShortcuts: root.hints.windowSwitcherAlternativeShortcuts
    function refresh(): void { root.hints.refresh() }
}
