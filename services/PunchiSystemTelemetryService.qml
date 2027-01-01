// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive service facade over the gated native telemetry adapter.
QtObject {
    id: root
    property var provider: null
    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var history: root.provider ? (root.provider.history ?? []) : []
    readonly property real cpuPercent: root.provider && root.provider.cpuPercent !== undefined
        ? Number(root.provider.cpuPercent) : -1
    readonly property real cpuTemperatureC: root.provider && root.provider.cpuTemperatureC !== undefined
        ? Number(root.provider.cpuTemperatureC) : -1
    readonly property real memoryPercent: root.provider && root.provider.memoryPercent !== undefined
        ? Number(root.provider.memoryPercent) : -1
    readonly property real memoryUsedGiB: root.provider && root.provider.memoryUsedGiB !== undefined
        ? Number(root.provider.memoryUsedGiB) : 0
    readonly property real memoryTotalGiB: root.provider && root.provider.memoryTotalGiB !== undefined
        ? Number(root.provider.memoryTotalGiB) : 0
    readonly property real rootDiskPercent: root.provider && root.provider.rootDiskPercent !== undefined
        ? Number(root.provider.rootDiskPercent) : -1
    readonly property real rootDiskUsedGiB: root.provider && root.provider.rootDiskUsedGiB !== undefined
        ? Number(root.provider.rootDiskUsedGiB) : 0
    readonly property real rootDiskTotalGiB: root.provider && root.provider.rootDiskTotalGiB !== undefined
        ? Number(root.provider.rootDiskTotalGiB) : 0
    readonly property bool gpuAvailable: !!(root.provider && root.provider.gpuAvailable)
    readonly property real gpuPercent: root.provider && root.provider.gpuPercent !== undefined
        ? Number(root.provider.gpuPercent) : -1
    readonly property real gpuTemperatureC: root.provider && root.provider.gpuTemperatureC !== undefined
        ? Number(root.provider.gpuTemperatureC) : -1
    readonly property string gpuVendor: root.provider && root.provider.gpuVendor
        ? String(root.provider.gpuVendor) : ""
    readonly property string gpuName: root.provider && root.provider.gpuName
        ? String(root.provider.gpuName) : ""
    readonly property string loadAverageText: root.provider && root.provider.loadAverageText
        ? String(root.provider.loadAverageText) : ""

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
}
