// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over the passive CUPS/IPP printer and print-job monitor.
QtObject {
    id: root
    property bool active: false
    property bool detailActive: false
    readonly property Native.PrinterControl control: Native.PrinterControl {
        active: root.active
        detailActive: root.detailActive
    }
    readonly property bool available: control.available
    readonly property bool hasPrinters: control.hasPrinters
    readonly property bool printing: control.printing
    readonly property bool hasError: control.hasError
    readonly property int printerCount: control.printerCount
    readonly property int activeJobCount: control.activeJobCount
    readonly property bool queueAppAvailable: control.queueAppAvailable
    readonly property bool settingsAvailable: control.settingsAvailable
    readonly property var printers: control.printers
    readonly property var jobs: control.jobs
    readonly property string statusText: control.statusText
    readonly property string lastError: control.lastError

    function refresh(): void { control.refresh() }
    function cancelJob(printerName: string, jobId: int): bool {
        return control.cancelJob(printerName, jobId)
    }
    function openQueue(): bool { return control.openQueue() }
    function openSettings(): bool { return control.openSettings() }
}
