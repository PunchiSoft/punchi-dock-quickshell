// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive service facade over the opt-in passive SNI StatusNotifierHost.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var items: root.provider && root.provider.items
        ? root.provider.items : []
    readonly property var menuItems: root.provider && root.provider.menuItems
        ? root.provider.menuItems : []
    readonly property string menuItemId: root.provider && root.provider.menuItemId
        ? String(root.provider.menuItemId) : ""
    readonly property int menuSerial: root.provider && root.provider.menuSerial !== undefined
        ? Number(root.provider.menuSerial) : 0

    signal submenuLoaded(string id, int menuId, var children)

    readonly property Connections providerSignals: Connections {
        target: root.provider
        ignoreUnknownSignals: true
        function onSubmenuLoaded(id, menuId, children) {
            root.submenuLoaded(id, menuId, children)
        }
    }

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function activate(id: string, x: int, y: int): bool {
        return !!(root.provider && typeof root.provider.activate === "function"
            && root.provider.activate(id, x, y))
    }
    function secondaryActivate(id: string, x: int, y: int): bool {
        return !!(root.provider && typeof root.provider.secondaryActivate === "function"
            && root.provider.secondaryActivate(id, x, y))
    }
    function contextMenu(id: string, x: int, y: int): bool {
        return !!(root.provider && typeof root.provider.contextMenu === "function"
            && root.provider.contextMenu(id, x, y))
    }
    function scroll(id: string, delta: int, horizontal: bool): bool {
        return !!(root.provider && typeof root.provider.scroll === "function"
            && root.provider.scroll(id, delta, horizontal))
    }
    function requestMenu(id: string): bool {
        return !!(root.provider && typeof root.provider.requestMenu === "function"
            && root.provider.requestMenu(id))
    }
    function requestSubmenu(id: string, menuId: int): bool {
        return !!(root.provider && typeof root.provider.requestSubmenu === "function"
            && root.provider.requestSubmenu(id, menuId))
    }
    function triggerMenuItem(id: string, commandId: int): bool {
        return !!(root.provider && typeof root.provider.triggerMenuItem === "function"
            && root.provider.triggerMenuItem(id, commandId))
    }
    function closeMenu(id: string): void {
        if (root.provider && typeof root.provider.closeMenu === "function")
            root.provider.closeMenu(id)
    }
    function cancelPendingMenu(): void {
        if (root.provider && typeof root.provider.cancelPendingMenu === "function")
            root.provider.cancelPendingMenu()
    }
}
