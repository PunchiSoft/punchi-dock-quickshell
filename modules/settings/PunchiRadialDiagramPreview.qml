// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Lightweight static schematic preview of Punchi Radial modeled on the Control
// Centre preview. Zero animations, timers, hover targets, live windows, or
// compositor calls; loaded only while Radial is active or being configured.
Rectangle {
    id: root
    objectName: "radialDiagramPreview"
    property string sizeMode: "normal"
    property int capacity: 8
    property string hoverAnimation: "radialHop"
    property bool showAppName: true
    property bool showTitle: true
    property bool showDots: true

    readonly property int safeCapacity: root.capacity === 6 || root.capacity === 10 ? root.capacity : 8
    readonly property real sizeScale: root.sizeMode === "small" ? 0.82 : (root.sizeMode === "large" ? 1.0 : 0.91)
    readonly property real diagramSize: Math.round(Kirigami.Units.gridUnit * 9.5 * root.sizeScale)
    readonly property real ringRadius: root.diagramSize * 0.37
    readonly property real slotSize: Math.max(16, Math.round(root.diagramSize * (root.safeCapacity === 10 ? 0.16 : 0.18)))
    readonly property real hopOffset: root.hoverAnimation === "radialHop" ? Math.round(slotSize * 0.24) : 0
    readonly property string sizeLabel: root.sizeMode === "small"
        ? qsTr("Small")
        : (root.sizeMode === "large" ? qsTr("Large") : qsTr("Normal"))

    implicitHeight: Math.round(Kirigami.Units.gridUnit * 11)
    color: Qt.alpha(Kirigami.Theme.textColor, 0.03)
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    radius: Kirigami.Units.cornerRadius
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Radial switcher diagram: %1 size, %2 windows per page").arg(root.sizeLabel).arg(root.safeCapacity)

    Item {
        id: ringCanvas
        objectName: "radialDiagramCanvas"
        anchors.centerIn: parent
        width: root.diagramSize + root.hopOffset * 2 + 8
        height: width

        Rectangle {
            anchors.centerIn: parent
            width: root.diagramSize
            height: width
            radius: width / 2
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.85)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        }

        // Inner center disk holding schematic text lines and page dots.
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(root.diagramSize * 0.44)
            height: width
            radius: width / 2
            color: Kirigami.Theme.alternateBackgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width * 0.78
                spacing: 4

                Rectangle {
                    objectName: "radialDiagramAppLine"
                    visible: root.showAppName
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: parent.width * 0.62
                    implicitHeight: 4
                    radius: 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.55)
                }

                Rectangle {
                    objectName: "radialDiagramTitleLine"
                    visible: root.showTitle
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: parent.width * 0.88
                    implicitHeight: 3
                    radius: 1.5
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.30)
                }

                Row {
                    objectName: "radialDiagramDots"
                    visible: root.showDots
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 3

                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: index === 0 ? 5 : 4
                            height: width
                            radius: width / 2
                            color: index === 0
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.28)
                        }
                    }
                }
            }
        }

        Repeater {
            id: slotRepeater
            model: root.safeCapacity
            delegate: Item {
                id: slotItem
                required property int index
                readonly property real angle: -Math.PI / 2 + (index * 2 * Math.PI) / root.safeCapacity
                readonly property bool isSelected: index === 0
                readonly property bool isMinimized: index === 2
                readonly property real effectiveRadius: root.ringRadius + (isSelected ? root.hopOffset : 0)
                width: root.slotSize
                height: root.slotSize
                x: Math.round(ringCanvas.width / 2 + effectiveRadius * Math.cos(angle) - width / 2)
                y: Math.round(ringCanvas.height / 2 + effectiveRadius * Math.sin(angle) - height / 2)

                Rectangle {
                    anchors.fill: parent
                    radius: Kirigami.Units.cornerRadius
                    opacity: slotItem.isMinimized ? 0.65 : 1.0
                    color: slotItem.isSelected
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.24)
                        : Kirigami.Theme.alternateBackgroundColor
                    border.width: slotItem.isSelected ? 2 : 1
                    border.color: slotItem.isSelected
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.24)

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(parent.width * 0.45)
                        height: width
                        radius: Math.max(2, Math.round(width * 0.25))
                        color: slotItem.isSelected
                            ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.35)
                    }

                    // Non-color minimized pill matching the live switcher.
                    Rectangle {
                        visible: slotItem.isMinimized
                        width: Math.max(8, Math.round(parent.width * 0.42))
                        height: 5
                        radius: 2.5
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        color: Kirigami.Theme.backgroundColor
                        border.width: 1
                        border.color: Kirigami.Theme.textColor
                    }
                }
            }
        }
    }
}
