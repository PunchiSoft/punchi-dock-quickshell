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
    readonly property bool canToggle: root.manualWritable
    readonly property string statusText: !root.available ? qsTr("Unavailable")
        : root.reading && !root.valid ? qsTr("Checking")
        : !root.valid ? qsTr("Unavailable")
        : root.active ? qsTr("On") : qsTr("Off")
    function setManualEnabled(enabled: bool): bool {
        if (!root.canToggle || typeof root.provider.setManualEnabled !== "function")
            return false
        return root.provider.setManualEnabled(enabled)
    }
}
