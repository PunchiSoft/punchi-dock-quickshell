// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Do Not Disturb row: reports Plasma's effective inhibition state, toggles
// manual Do Not Disturb through plasmanotifyrc, and keeps native notification
// settings one click away.
ColumnLayout {
    id: root
    property var control: null
    objectName: "topBarDoNotDisturbControl"
    spacing: Kirigami.Units.smallSpacing
    signal settingsRequested()
    function focusFirst(): void {
        if (dndSwitch.enabled) dndSwitch.forceActiveFocus(Qt.PopupFocusReason)
        else settingsButton.forceActiveFocus(Qt.PopupFocusReason)
    }
    PunchiTopBarControlRow {
        iconName: root.control && root.control.active
            ? "notifications-disabled" : "notifications"
        title: qsTr("Do Not Disturb")
        statusText: root.control ? root.control.statusText : qsTr("Unavailable")
        Switch {
            id: dndSwitch
            objectName: "topBarDoNotDisturbSwitch"
            PunchiPointerCursor {}
            checked: !!(root.control && root.control.manualActive)
            enabled: !!(root.control && root.control.canToggle)
            Accessible.name: qsTr("Do Not Disturb")
            onToggled: {
                const requested = checked
                checked = Qt.binding(() => !!(root.control && root.control.manualActive))
                if (root.control) root.control.setManualEnabled(requested)
            }
        }
        ToolButton {
            id: settingsButton
            objectName: "topBarDoNotDisturbSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            Accessible.name: qsTr("Notification settings")
            onClicked: root.settingsRequested()
        }
    }
}
