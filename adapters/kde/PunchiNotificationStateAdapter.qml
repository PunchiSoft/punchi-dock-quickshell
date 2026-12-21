// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Effective Do Not Disturb state of Plasma's notification server plus manual
// persistence via plasmanotifyrc [DoNotDisturb] Until. Plasma retains ownership
// of org.freedesktop.Notifications and external inhibitors.
QtObject {
    id: root
    property bool active: false
    readonly property Native.NotificationStateControl control: Native.NotificationStateControl {
        monitoring: root.active
    }
    readonly property bool available: root.control.available
    readonly property bool reading: root.control.reading
    readonly property bool valid: root.control.valid
    readonly property bool inhibited: root.control.inhibited
    readonly property bool manualActive: root.control.manualActive
    readonly property bool manualWritable: root.control.manualWritable
    readonly property string ownerState: root.control.ownerState
    readonly property bool absenceSettled: root.control.absenceSettled
    readonly property string lastError: root.control.lastError
    function refresh(): void { root.control.refresh() }
    function setManualEnabled(enabled: bool): bool {
        return root.control.setManualEnabled(enabled)
    }
}
