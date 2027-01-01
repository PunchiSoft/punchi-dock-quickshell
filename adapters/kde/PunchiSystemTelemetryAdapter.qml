// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Punchi.Kde as Native

Item {
    id: root
    property bool active: false
    property bool fastSampling: false
    readonly property bool available: control.available
    readonly property var history: root.fastSampling ? control.history : []
    readonly property real cpuPercent: control.cpuPercent
    readonly property real cpuTemperatureC: control.cpuTemperatureC
    readonly property real memoryPercent: control.memoryPercent
    readonly property real memoryUsedGiB: control.memoryUsedGiB
    readonly property real memoryTotalGiB: control.memoryTotalGiB
    readonly property real rootDiskPercent: control.rootDiskPercent
    readonly property real rootDiskUsedGiB: control.rootDiskUsedGiB
    readonly property real rootDiskTotalGiB: control.rootDiskTotalGiB
    readonly property bool gpuAvailable: control.gpuAvailable
    readonly property real gpuPercent: control.gpuPercent
    readonly property real gpuTemperatureC: control.gpuTemperatureC
    readonly property string gpuVendor: control.gpuVendor
    readonly property string gpuName: control.gpuName
    readonly property string loadAverageText: control.loadAverageText

    function refresh(): void { control.refresh() }

    visible: false
    Native.SystemTelemetryControl {
        id: control
        active: root.active
        fastSampling: root.fastSampling
    }
}
