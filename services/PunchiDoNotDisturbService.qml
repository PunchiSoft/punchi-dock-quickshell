// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Effective Do Not Disturb status from Plasma's notification server and
// manual DND toggle through plasmanotifyrc [DoNotDisturb] Until. A pending or
// invalid D-Bus read never poses as Off, and manual toggling leaves external
// application/fullscreen inhibitors intact.
QtObject {
    id: root
    property var provider: null
    readonly property bool available: root.provider !== null
        && root.provider.available === true
    readonly property bool reading: root.provider !== null
        && root.provider.reading === true
    readonly property bool valid: root.provider !== null
        && root.provider.valid === true
    readonly property bool active: root.available && root.valid
        && root.provider.inhibited === true
    readonly property bool manualActive: root.provider !== null
        && root.provider.manualActive === true
    readonly property bool manualWritable: root.provider !== null
        && root.provider.manualWritable === true
    readonly property string ownerState: root.provider !== null
        && typeof root.provider.ownerState === "string"
        ? root.provider.ownerState
        : (root.available ? "present" : "unknown")
    readonly property bool absenceSettled: root.provider !== null
        && root.provider.absenceSettled === true
    readonly property string effectiveState: root.ownerState === "checking" ? "checking"
        : !root.available ? "unknown"
        : root.reading && !root.valid ? "checking"
        : !root.valid ? "unknown"
        : root.active ? "on" : "off"
    readonly property bool canToggle: root.manualWritable
    readonly property string statusText: root.effectiveState === "checking" ? qsTr("Checking")
        : root.effectiveState === "on" ? qsTr("On")
        : root.effectiveState === "off" ? qsTr("Off")
        : qsTr("Unavailable")
    function setManualEnabled(enabled: bool): bool {
        if (!root.canToggle || typeof root.provider.setManualEnabled !== "function")
            return false
        return root.provider.setManualEnabled(enabled)
    }
}
