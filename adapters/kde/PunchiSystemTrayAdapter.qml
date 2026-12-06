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
    readonly property int menuSerial: control.menuSerial

    signal submenuLoaded(string id, int menuId, var children)

    function refresh(): void { control.refresh() }
    function activate(id: string, x: int, y: int): bool { return control.activate(id, x, y) }
    function secondaryActivate(id: string, x: int, y: int): bool { return control.secondaryActivate(id, x, y) }
    function contextMenu(id: string, x: int, y: int): bool { return control.contextMenu(id, x, y) }
    function scroll(id: string, delta: int, horizontal: bool): bool { return control.scroll(id, delta, horizontal) }
    function requestMenu(id: string): bool { return control.requestMenu(id) }
    function requestSubmenu(id: string, menuId: int): bool { return control.requestSubmenu(id, menuId) }
    function triggerMenuItem(id: string, commandId: int): bool { return control.triggerMenuItem(id, commandId) }
    function closeMenu(id: string): void { control.closeMenu(id) }
    function cancelPendingMenu(): void { control.cancelPendingMenu() }

    visible: false
    Native.SystemTrayHostControl {
        id: control
        active: root.active
        onSubmenuLoaded: function(key, menuId, children) {
            root.submenuLoaded(key, menuId, children)
        }
    }
}
