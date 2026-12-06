// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Desktops tab inside the Clock Balloon exposing interactive KWin virtual
// desktop switching, creation, and removal without displacing KWin ownership.
ColumnLayout {
    id: root
    property var desktops: null

    objectName: "clockDesktopsTab"
    spacing: Kirigami.Units.smallSpacing * 1.5

    readonly property bool isAvailable: !!(root.desktops && root.desktops.available)
    readonly property var desktopList: root.isAvailable && root.desktops.desktops
        ? root.desktops.desktops : []
    readonly property int desktopCount: root.desktopList.length

    PunchiTopBarSection {
        Layout.fillWidth: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                objectName: "clockDesktopsHeading"
                text: root.isAvailable
                    ? qsTr("Virtual desktops (%1)").arg(root.desktopCount)
                    : qsTr("Virtual desktops")
                font.bold: true
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }

            Button {
                objectName: "clockDesktopsAddButton"
                PunchiPointerCursor {}
                icon.name: "list-add"
                text: qsTr("New desktop")
                enabled: root.isAvailable && root.desktopCount < 20
                    && !(root.desktops && root.desktops.busy)
                Accessible.name: text
                onClicked: {
                    if (root.desktops && typeof root.desktops.createDesktop === "function")
                        root.desktops.createDesktop("")
                }
            }
        }

        GridLayout {
            visible: root.isAvailable && root.desktopCount > 0
            Layout.fillWidth: true
            columns: Math.max(2, Math.min(3, Math.ceil(root.desktopCount / 2)))
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            Repeater {
                model: root.desktopList
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool isCurrent: !!(root.desktops
                        && root.desktops.currentDesktopId === card.modelData.id)
                    readonly property real targetHeight: Math.round(Kirigami.Units.gridUnit * 3.4)
                    objectName: "clockDesktopsTile-" + card.modelData.id
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: targetHeight
                    Layout.preferredHeight: targetHeight
                    implicitHeight: targetHeight
                    radius: Kirigami.Units.cornerRadius
                    color: isCurrent
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                        : Qt.alpha(Kirigami.Theme.backgroundColor, 0.55)
                    border.width: 1
                    border.color: isCurrent
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.14)

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.desktops && typeof root.desktops.switchDesktop === "function")
                                root.desktops.switchDesktop(card.modelData.id)
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing * 0.75

                        Rectangle {
                            implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.25)
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: card.isCurrent
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.12)
                            Layout.alignment: Qt.AlignVCenter

                            Label {
                                anchors.centerIn: parent
                                text: String((card.modelData.position !== undefined
                                    ? Number(card.modelData.position) : 0) + 1)
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                color: card.isCurrent
                                    ? Kirigami.Theme.highlightedTextColor
                                    : Kirigami.Theme.textColor
                                textFormat: Text.PlainText
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            Label {
                                text: card.modelData.name
                                    ? String(card.modelData.name)
                                    : qsTr("Desktop %1").arg((card.modelData.position || 0) + 1)
                                font.weight: card.isCurrent ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }

                            Label {
                                visible: card.isCurrent
                                text: qsTr("Current")
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.highlightColor
                                textFormat: Text.PlainText
                            }
                        }

                        ToolButton {
                            objectName: "clockDesktopsRemove-" + card.modelData.id
                            PunchiPointerCursor {}
                            visible: root.desktopCount > 1
                            enabled: !(root.desktops && root.desktops.busy)
                            icon.name: "list-remove"
                            Accessible.name: qsTr("Remove %1").arg(card.modelData.name || card.modelData.id)
                            ToolTip.visible: hovered
                            ToolTip.delay: Kirigami.Units.toolTipDelay
                            ToolTip.text: qsTr("Remove desktop")
                            onClicked: {
                                if (root.desktops && typeof root.desktops.removeDesktop === "function")
                                    root.desktops.removeDesktop(card.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        Label {
            visible: !root.isAvailable
            text: qsTr("Virtual desktop management requires an active KWin session.")
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
            textFormat: Text.PlainText
        }
    }
}
