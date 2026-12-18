// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Camera privacy status balloon: displays detected PipeWire video sources,
// live in-use status, and applications actively reading video frames.
ColumnLayout {
    id: root
    property var control: null
    property bool reducedMotion: false
    objectName: "topBarCameraControl"
    spacing: Kirigami.Units.smallSpacing

    readonly property bool available: !!(root.control && root.control.available)
    readonly property bool inUse: !!(root.control && root.control.inUse)
    readonly property var cameras: root.control && Array.isArray(root.control.cameras)
        ? root.control.cameras : []
    readonly property var activeApps: root.control && Array.isArray(root.control.activeApps)
        ? root.control.activeApps : []

    function focusFirst(): void {}

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: root.inUse ? "camera-on-symbolic" : "camera-off-symbolic"
            fallback: "camera-web-symbolic"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: root.inUse ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            text: qsTr("Camera")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Rectangle {
            objectName: "topBarCameraStatusBadge"
            visible: root.available
            radius: height / 2
            implicitHeight: statusBadgeLabel.implicitHeight + Kirigami.Units.smallSpacing
            implicitWidth: statusBadgeLabel.implicitWidth + Kirigami.Units.mediumSpacing * 2
            color: root.inUse
                ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.18)
                : Qt.alpha(Kirigami.Theme.textColor, 0.08)
            border.width: 1
            border.color: root.inUse
                ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.45)
                : Qt.alpha(Kirigami.Theme.textColor, 0.16)

            Label {
                id: statusBadgeLabel
                anchors.centerIn: parent
                text: root.inUse ? qsTr("In use") : qsTr("Idle")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: root.inUse ? Font.DemiBold : Font.Normal
                color: root.inUse ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Label {
        objectName: "topBarCameraEmpty"
        visible: !root.available || root.cameras.length === 0
        Layout.fillWidth: true
        text: root.available
            ? qsTr("No cameras detected on this system.")
            : qsTr("PipeWire camera monitor is unavailable.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available && root.cameras.length > 0

        Repeater {
            model: root.cameras
            delegate: PunchiCameraRow {}
        }
    }

    ColumnLayout {
        objectName: "topBarCameraAppsSection"
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.available && root.inUse && root.activeApps.length > 0

        Label {
            Layout.fillWidth: true
            text: qsTr("Active applications")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
            color: Kirigami.Theme.disabledTextColor
            textFormat: Text.PlainText
        }

        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: root.activeApps
                delegate: Rectangle {
                    id: appChip
                    required property var modelData
                    required property int index
                    objectName: "topBarCameraApp-" + appChip.index
                    radius: Kirigami.Units.cornerRadius
                    implicitHeight: appChipLabel.implicitHeight + Kirigami.Units.smallSpacing
                    implicitWidth: appChipLabel.implicitWidth + Kirigami.Units.mediumSpacing * 2
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.3)

                    Label {
                        id: appChipLabel
                        anchors.centerIn: parent
                        text: appChip.modelData && appChip.modelData.name
                            ? String(appChip.modelData.name) : ""
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }

    component PunchiCameraRow: Rectangle {
        id: camCard
        required property var modelData
        required property int index
        readonly property string camName: modelData && modelData.name ? String(modelData.name) : ""
        readonly property string stateText: modelData && modelData.stateText ? String(modelData.stateText) : ""
        readonly property bool activeCamera: !!(modelData && modelData.inUse)

        objectName: "topBarCameraRow-" + camCard.index
        Layout.fillWidth: true
        implicitHeight: camRow.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: camCard.activeCamera
            ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.1)
            : Qt.alpha(Kirigami.Theme.textColor, 0.04)
        border.width: 1
        border.color: camCard.activeCamera
            ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.4)
            : Qt.alpha(Kirigami.Theme.textColor, 0.1)

        RowLayout {
            id: camRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.mediumSpacing
            anchors.rightMargin: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: camCard.activeCamera ? "camera-on-symbolic" : "camera-web-symbolic"
                fallback: "camera-web"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                isMask: true
                color: camCard.activeCamera ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                Accessible.ignored: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: camCard.camName
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Label {
                    Layout.fillWidth: true
                    text: camCard.stateText
                    font: Kirigami.Theme.smallFont
                    color: camCard.activeCamera
                        ? Kirigami.Theme.negativeTextColor
                        : Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
