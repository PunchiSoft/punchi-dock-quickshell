// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Global Plasma light/dark LookAndFeel boundary.
QtObject {
    id: root
    property bool active: false
    readonly property Native.ThemeModeControl control: Native.ThemeModeControl {
        active: root.active
    }
    readonly property bool available: root.control.available
    readonly property bool darkMode: root.control.darkMode
    readonly property bool pending: root.control.pending
    readonly property string currentPackage: root.control.currentPackage
    readonly property string lightPackage: root.control.lightPackage
    readonly property string darkPackage: root.control.darkPackage
    readonly property string targetPackage: root.control.targetPackage
    readonly property string lastError: root.control.lastError
    function refresh(): void { root.control.refresh() }
    function toggle(): bool { return root.control.toggle() }
}
