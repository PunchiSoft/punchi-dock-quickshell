// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive service facade over PunchiVirtualDesktopAdapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var desktops: root.provider && root.provider.desktops
        ? root.provider.desktops : []
    readonly property int desktopCount: root.desktops.length
    readonly property string currentDesktopId: root.provider && root.provider.currentDesktopId
        ? String(root.provider.currentDesktopId) : ""
    readonly property int desktopRows: root.provider && root.provider.desktopRows !== undefined
        ? Math.max(1, Number(root.provider.desktopRows)) : 1
    readonly property bool busy: !!(root.provider && root.provider.busy)
    readonly property string lastError: root.provider && root.provider.lastError
        ? String(root.provider.lastError) : ""
    readonly property string currentDesktopName: {
        for (const item of root.desktops)
            if (item && item.id === root.currentDesktopId) return String(item.name || "")
        return ""
    }

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function switchDesktop(id: string): bool {
        return !!(root.provider && typeof root.provider.switchDesktop === "function"
            && root.provider.switchDesktop(id))
    }
    function createDesktop(name: string): bool {
        return !!(root.provider && typeof root.provider.createDesktop === "function"
            && root.provider.createDesktop(name))
    }
    function removeDesktop(id: string): bool {
        return !!(root.provider && typeof root.provider.removeDesktop === "function"
            && root.provider.removeDesktop(id))
    }
    function renameDesktop(id: string, name: string): bool {
        return !!(root.provider && typeof root.provider.renameDesktop === "function"
            && root.provider.renameDesktop(id, name))
    }
}
