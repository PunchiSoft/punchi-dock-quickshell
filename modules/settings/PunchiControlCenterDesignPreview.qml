// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Native schematic preview of the Control Centre in A · Compact (controls +
// Media) vs B · Notifications (controls + integrated Notifications section)
// using live Kirigami palette colors.
Rectangle {
    id: root
    property bool split: false
    readonly property bool narrowStacked: false
    readonly property bool effectiveSplit: false
    readonly property real availableSurfaceWidth: Math.max(0, root.width - Kirigami.Units.largeSpacing * 2)
    readonly property real targetSurfaceWidth: Kirigami.Units.gridUnit * 20

    objectName: "controlCenterLayoutPreview"
    implicitHeight: previewSurface.implicitHeight + Kirigami.Units.largeSpacing * 2
    color: Qt.alpha(Kirigami.Theme.textColor, 0.03)
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    radius: Kirigami.Units.cornerRadius
    Accessible.role: Accessible.StaticText
    Accessible.name: root.split ? qsTr("Notifications design preview") : qsTr("Compact design preview")

    readonly property color cardColor: Kirigami.Theme.alternateBackgroundColor
    readonly property color cardBorder: Qt.alpha(Kirigami.Theme.textColor, 0.14)

    Rectangle {
        id: previewSurface
        objectName: "controlCenterPreviewSurface"
        anchors.centerIn: parent
        width: root.width > 0
            ? Math.min(root.availableSurfaceWidth, root.targetSurfaceWidth)
            : root.targetSurfaceWidth
        implicitHeight: previewGrid.implicitHeight + Kirigami.Units.mediumSpacing * 2
        height: implicitHeight
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
        radius: Kirigami.Units.cornerRadius * 1.5

        GridLayout {
            id: previewGrid
            anchors.fill: parent
            anchors.margins: Kirigami.Units.mediumSpacing
            columns: root.effectiveSplit ? 2 : 1
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                objectName: "designPreviewControlsPane"
                Layout.fillWidth: true
                Layout.preferredWidth: root.effectiveSplit ? 12 : 1
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [
                            {icon: "network-wireless-symbolic", label: qsTr("Wi-Fi")},
                            {icon: "network-bluetooth-symbolic", label: qsTr("Bluetooth")}
                        ]
                        delegate: Rectangle {
                            id: miniConn
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: Kirigami.Units.gridUnit * 1.65
                            radius: Kirigami.Units.cornerRadius
                            color: root.cardColor
                            border.width: 1
                            border.color: root.cardBorder
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 4
                                Kirigami.Icon {
                                    source: miniConn.modelData.icon
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                    Accessible.ignored: true
                                }
                                Label {
                                    text: miniConn.modelData.label
                                    font: Kirigami.Theme.smallFont
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                }
                                Rectangle {
                                    implicitWidth: Kirigami.Units.gridUnit * 0.9
                                    implicitHeight: Kirigami.Units.gridUnit * 0.45
                                    radius: height / 2
                                    color: Kirigami.Theme.highlightColor
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [
                            "notifications-disabled",
                            "device-notifier",
                            "user-desktop"
                        ]
                        delegate: Rectangle {
                            id: miniTile
                            required property string modelData
                            Layout.fillWidth: true
                            implicitHeight: Kirigami.Units.gridUnit * 1.6
                            radius: Kirigami.Units.cornerRadius
                            color: root.cardColor
                            border.width: 1
                            border.color: root.cardBorder
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                source: miniTile.modelData
                                width: Kirigami.Units.iconSizes.small
                                height: width
                                Accessible.ignored: true
                            }
                        }
                    }
                }

                Repeater {
                    model: [
                        {icon: "brightness-high-symbolic", label: qsTr("Brightness"), fill: 0.65},
                        {icon: "audio-volume-high-symbolic", label: qsTr("Volume"), fill: 0.48}
                    ]
                    delegate: Rectangle {
                        id: miniBand
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Kirigami.Units.gridUnit * 1.7
                        radius: Kirigami.Units.cornerRadius
                        color: root.cardColor
                        border.width: 1
                        border.color: root.cardBorder
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 2
                            RowLayout {
                                spacing: 4
                                Kirigami.Icon {
                                    source: miniBand.modelData.icon
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.85
                                    Layout.preferredHeight: Layout.preferredWidth
                                    Accessible.ignored: true
                                }
                                Label {
                                    text: miniBand.modelData.label
                                    font: Kirigami.Theme.smallFont
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 3
                                radius: 1.5
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                                Rectangle {
                                    width: parent.width * miniBand.modelData.fill
                                    height: parent.height
                                    radius: parent.radius
                                    color: Kirigami.Theme.highlightColor
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                objectName: "designPreviewMediaPane"
                visible: !root.split
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 1
                implicitHeight: Kirigami.Units.gridUnit * 3.1
                radius: Kirigami.Units.cornerRadius
                color: root.cardColor
                border.width: 1
                border.color: root.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Rectangle {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            Layout.preferredHeight: Kirigami.Units.gridUnit * 2
                            radius: Kirigami.Units.cornerRadius
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                source: "media-optical-symbolic"
                                width: Kirigami.Units.iconSizes.smallMedium
                                height: width
                                Accessible.ignored: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: qsTr("Media")
                                font.weight: Font.Medium
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 3
                                radius: 1.5
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                                Rectangle {
                                    width: parent.width * 0.42
                                    height: parent.height
                                    radius: parent.radius
                                    color: Kirigami.Theme.highlightColor
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4
                            Layout.preferredHeight: Kirigami.Units.gridUnit * 1.4
                            radius: Kirigami.Units.cornerRadius
                            color: Kirigami.Theme.highlightColor
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                source: "media-playback-pause-symbolic"
                                width: Kirigami.Units.iconSizes.small
                                height: width
                                color: Kirigami.Theme.highlightedTextColor
                                Accessible.ignored: true
                            }
                        }
                    }
                }
            }

            Rectangle {
                objectName: "designPreviewNotificationsPane"
                visible: root.split
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 1
                implicitHeight: previewNotificationsCol.implicitHeight + Kirigami.Units.smallSpacing * 2
                radius: Kirigami.Units.cornerRadius
                color: root.cardColor
                border.width: 1
                border.color: root.cardBorder

                ColumnLayout {
                    id: previewNotificationsCol
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Label {
                            text: qsTr("Notifications")
                            font.weight: Font.DemiBold
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }
                        Rectangle {
                            implicitWidth: 6
                            implicitHeight: 6
                            radius: 3
                            color: Kirigami.Theme.highlightColor
                        }
                        Kirigami.Icon {
                            source: "settings-configure"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.8
                            Layout.preferredHeight: Layout.preferredWidth
                            opacity: 0.75
                            Accessible.ignored: true
                        }
                    }

                    Repeater {
                        model: 2
                        delegate: Rectangle {
                            id: miniNotif
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: Kirigami.Units.gridUnit * 1.45
                            radius: Kirigami.Units.cornerRadius * 0.75
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 4
                                Kirigami.Icon {
                                    source: "notifications-symbolic"
                                    isMask: true
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.8
                                    Layout.preferredHeight: Layout.preferredWidth
                                    opacity: 0.7
                                    Accessible.ignored: true
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Rectangle {
                                        Layout.preferredWidth: parent.width * (miniNotif.index === 0 ? 0.55 : 0.42)
                                        implicitHeight: 3
                                        radius: 1.5
                                        color: Qt.alpha(Kirigami.Theme.textColor, 0.45)
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: parent.width * (miniNotif.index === 0 ? 0.82 : 0.68)
                                        implicitHeight: 2.5
                                        radius: 1.25
                                        color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
