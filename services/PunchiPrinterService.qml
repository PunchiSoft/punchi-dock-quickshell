// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive service facade over the CUPS/IPP printer and print-job adapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property bool hasPrinters: !!(root.provider && root.provider.hasPrinters)
    readonly property bool printing: !!(root.provider && root.provider.printing)
    readonly property bool hasError: !!(root.provider && root.provider.hasError)
    readonly property int printerCount: root.provider && root.provider.printerCount !== undefined
        ? Number(root.provider.printerCount) : root.printers.length
    readonly property int activeJobCount: root.provider && root.provider.activeJobCount !== undefined
        ? Number(root.provider.activeJobCount) : root.jobs.length
    readonly property bool queueAppAvailable: !!(root.provider && root.provider.queueAppAvailable)
    readonly property bool settingsAvailable: !!(root.provider && root.provider.settingsAvailable)
    readonly property var printers: root.provider
        ? PunchiNativeLists.toArray(root.provider.printers) : []
    readonly property var jobs: root.provider
        ? PunchiNativeLists.toArray(root.provider.jobs) : []
    readonly property string statusText: root.provider && root.provider.statusText
        ? String(root.provider.statusText) : ""
    readonly property string lastError: root.provider && root.provider.lastError
        ? String(root.provider.lastError) : ""

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function cancelJob(printerName: string, jobId: int): bool {
        return !!(root.provider && typeof root.provider.cancelJob === "function"
            && root.provider.cancelJob(printerName, jobId))
    }
    function openQueue(): bool {
        return !!(root.provider && typeof root.provider.openQueue === "function"
            && root.provider.openQueue())
    }
    function openSettings(): bool {
        return !!(root.provider && typeof root.provider.openSettings === "function"
            && root.provider.openSettings())
    }
}
