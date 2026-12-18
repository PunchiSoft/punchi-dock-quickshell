// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over the passive PipeWire camera-in-use monitor.
QtObject {
    id: root
    property bool active: false
    readonly property Native.CameraMonitorControl control: Native.CameraMonitorControl {
        active: root.active
    }
    readonly property bool available: control.available
    readonly property bool hasCameras: control.hasCameras
    readonly property bool inUse: control.inUse
    readonly property int cameraCount: control.cameraCount
    readonly property int activeCameraCount: control.activeCameraCount
    readonly property var cameras: control.cameras
    readonly property var activeApps: control.activeApps
    readonly property string statusText: control.statusText
}
