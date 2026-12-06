// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Punchi.Kde as Native

Item {
    id: root
    property bool active: false
    readonly property bool available: control.available
    readonly property var items: control.items
    readonly property var menuItems: control.menuItems
    readonly property string menuItemId: control.menuItemId

    function refresh(): void { control.refresh() }
    function activate(id: string, x: int, y: int): bool { return control.activate(id, x, y) }
    function secondaryActivate(id: string, x: int, y: int): bool { return control.secondaryActivate(id, x, y) }
    function requestMenu(id: string): bool { return control.requestMenu(id) }
    function triggerMenuItem(id: string, commandId: int): bool { return control.triggerMenuItem(id, commandId) }

    visible: false
    Native.SystemTrayHostControl {
        id: control
        active: root.active
    }
}
