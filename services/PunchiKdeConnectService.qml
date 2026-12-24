// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive service facade over KDE Connect's org.kde.kdeconnect D-Bus adapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var devices: root.provider
        ? PunchiNativeLists.toArray(root.provider.devices) : []
    readonly property int deviceCount: root.provider && root.provider.deviceCount !== undefined
        ? Number(root.provider.deviceCount) : root.devices.length
    readonly property int reachableCount: root.provider && root.provider.reachableCount !== undefined
        ? Number(root.provider.reachableCount) : 0
    readonly property string statusText: root.provider && root.provider.statusText
        ? String(root.provider.statusText) : ""

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function pingDevice(deviceId: string): bool {
        return !!(root.provider && typeof root.provider.pingDevice === "function"
            && root.provider.pingDevice(deviceId))
    }
    function ringDevice(deviceId: string): bool {
        return !!(root.provider && typeof root.provider.ringDevice === "function"
            && root.provider.ringDevice(deviceId))
    }
    function browseDevice(deviceId: string): bool {
        return !!(root.provider && typeof root.provider.browseDevice === "function"
            && root.provider.browseDevice(deviceId))
    }
}
