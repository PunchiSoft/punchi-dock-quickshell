// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over KDE Connect's org.kde.kdeconnect D-Bus daemon.
QtObject {
    id: root
    property bool active: false
    readonly property Native.KdeConnectControl control: Native.KdeConnectControl {
        active: root.active
    }
    readonly property bool available: control.available
    readonly property var devices: control.devices
    readonly property int deviceCount: control.deviceCount
    readonly property int reachableCount: control.reachableCount
    readonly property string statusText: control.statusText

    function refresh(): void { control.refresh() }
    function pingDevice(deviceId: string): bool { return control.pingDevice(deviceId) }
    function ringDevice(deviceId: string): bool { return control.ringDevice(deviceId) }
    function browseDevice(deviceId: string): bool { return control.browseDevice(deviceId) }
}
