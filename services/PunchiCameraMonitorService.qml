// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive service facade over the passive PipeWire camera-in-use adapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property bool hasCameras: !!(root.provider && root.provider.hasCameras)
    readonly property bool inUse: !!(root.provider && root.provider.inUse)
    readonly property int cameraCount: root.provider && root.provider.cameraCount !== undefined
        ? Number(root.provider.cameraCount) : root.cameras.length
    readonly property int activeCameraCount: root.provider && root.provider.activeCameraCount !== undefined
        ? Number(root.provider.activeCameraCount) : 0
    readonly property var cameras: root.provider
        ? PunchiNativeLists.toArray(root.provider.cameras) : []
    readonly property var activeApps: root.provider
        ? PunchiNativeLists.toArray(root.provider.activeApps) : []
    readonly property string statusText: root.provider && root.provider.statusText
        ? String(root.provider.statusText) : ""
}
