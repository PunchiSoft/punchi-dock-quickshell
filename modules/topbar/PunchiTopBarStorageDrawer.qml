// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Inline USB storage drawer embedded inside Control Centre. The header remains
// pinned while the device list scrolls inside reserved PunchiVerticalScrollBar
// clearance so action buttons never overlap the track.
Rectangle {
    id: root
    property var control: null
    readonly property var devices: root.control ? root.control.devices : []
    signal closeRequested()
    signal settingsRequested()

    objectName: "topBarStorageDrawer"
    radius: Kirigami.Units.cornerRadius * 1.5
    color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.08))
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.35)

    function focusFirst(): void {
        closeBtn.forceActiveFocus(Qt.PopupFocusReason)
    }

    function clearTransientResult(): void {
        storageContent.clearTransientResult()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing * 1.5
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                objectName: "topBarStorageDrawerTitle"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.devices.length > 0
                    ? qsTr("Removable storage (%1)").arg(root.devices.length)
                    : qsTr("Removable storage")
                textFormat: Text.PlainText
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: Kirigami.Theme.textColor
                elide: Text.ElideRight
            }

            Label {
                objectName: "topBarStorageOutcome"
                visible: storageContent.outcomeText.length > 0
                text: storageContent.outcomeText
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: root.control && root.control.lastSuccess === false
                    ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
            }

            ToolButton {
                id: settingsBtn
                objectName: "topBarStorageDrawerSettings"
                PunchiPointerCursor {}
                icon.name: "settings-configure"
                Accessible.name: qsTr("Removable devices settings")
                PunchiBalloonTooltip {
                    objectName: "topBarStorageDrawerSettingsTooltip"
                    targetItem: settingsBtn
                    text: qsTr("Removable devices settings")
                    visible: settingsBtn.hovered
                }
                onClicked: root.settingsRequested()
            }

            ToolButton {
                id: closeBtn
                objectName: "topBarStorageDrawerClose"
                PunchiPointerCursor {}
                icon.name: "window-close-symbolic"
                Accessible.name: qsTr("Close removable storage drawer")
                PunchiBalloonTooltip {
                    objectName: "topBarStorageDrawerCloseTooltip"
                    targetItem: closeBtn
                    text: qsTr("Close")
                    visible: closeBtn.hovered
                }
                onClicked: root.closeRequested()
            }
        }

        Flickable {
            id: drawerFlick
            objectName: "topBarStorageDrawerFlickable"
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: storageContent.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: drawerScrollBar
                objectName: "topBarStorageDrawerScrollBar"
            }

            PunchiTopBarStorageControl {
                id: storageContent
                objectName: "topBarStorageDrawerContent"
                width: Math.max(0, drawerFlick.width - drawerScrollBar.clearance)
                control: root.control
                forceVisible: true
                showHeader: false
                onSettingsRequested: root.settingsRequested()
            }
        }
    }
}
