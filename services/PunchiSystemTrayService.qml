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
    function requestMenu(id: string): bool {
        return !!(root.provider && typeof root.provider.requestMenu === "function"
            && root.provider.requestMenu(id))
    }
    function triggerMenuItem(id: string, commandId: int): bool {
        return !!(root.provider && typeof root.provider.triggerMenuItem === "function"
            && root.provider.triggerMenuItem(id, commandId))
    }
}
