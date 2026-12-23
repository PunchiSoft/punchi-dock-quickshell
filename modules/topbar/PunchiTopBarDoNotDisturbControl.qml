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
    readonly property bool absenceConfirmed: !!(root.control
        && root.control.ownerState === "absent"
        && root.control.absenceSettled === true)
    objectName: "topBarDoNotDisturbControl"
    spacing: Kirigami.Units.smallSpacing
    signal settingsRequested()
    signal enableFallbackRequested()
    function focusFirst(): void {
        if (dndSwitch.enabled) dndSwitch.forceActiveFocus(Qt.PopupFocusReason)
        else if (root.absenceConfirmed) enableFallbackButton.forceActiveFocus(Qt.PopupFocusReason)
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
    Rectangle {
        id: unavailableBanner
        objectName: "topBarDoNotDisturbUnavailableBanner"
        Layout.fillWidth: true
        visible: root.absenceConfirmed
        implicitHeight: bannerLayout.implicitHeight + Kirigami.Units.mediumSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.10)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.35)

        ColumnLayout {
            id: bannerLayout
            anchors.fill: parent
            anchors.margins: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: "dialog-warning-symbolic"
                    fallback: "dialog-warning"
                    isMask: true
                    color: Kirigami.Theme.negativeTextColor
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    Layout.alignment: Qt.AlignTop
                    Accessible.ignored: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Notifications are turned off")
                        font.family: Kirigami.Theme.smallFont.family
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.negativeTextColor
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Nothing is showing your alerts right now. Turn them on in the panel to see them here, or check KDE settings.")
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.textColor
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Button {
                    id: enableFallbackButton
                    objectName: "topBarDoNotDisturbEnableFallback"
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("Turn on here")
                    onClicked: root.enableFallbackRequested()
                }

                Button {
                    id: kdeNotificationsButton
                    objectName: "topBarDoNotDisturbKdeSettings"
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: qsTr("KDE settings")
                    onClicked: root.settingsRequested()
                }
            }
        }
    }
}
