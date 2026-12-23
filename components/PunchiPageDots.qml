// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../config/PunchiMotion.js" as PunchiMotion

// Reusable indicator strip for multi-page/multi-window surfaces.
// Renders clickable dots with a sliding selection capsule up to `maxDots`
// items, and switches to a compact plain-text counter ("3 of 8") beyond that.
Item {
    id: root
    property int count: 0
    property int currentIndex: 0
    property int maxDots: 5
    property bool reducedMotion: false
    property var paletteValue: null
    property string itemLabel: qsTr("Item")
    property int dotSize: 6
    property int activeCapsuleWidth: 18
    property int dotSpacing: 6
    property int hitHeight: 20

    signal selectRequested(int index)

    readonly property bool counterMode: root.count > root.maxDots
    readonly property color activeColor: root.paletteValue
        ? root.paletteValue.highlight : Kirigami.Theme.highlightColor
    readonly property color inactiveColor: Qt.alpha(
        root.paletteValue ? root.paletteValue.text : Kirigami.Theme.textColor, 0.32)
    readonly property color textColor: root.paletteValue
        ? root.paletteValue.text : Kirigami.Theme.textColor

    implicitWidth: root.count <= 1
        ? 0
        : (root.counterMode
            ? counterLabel.implicitWidth + Kirigami.Units.smallSpacing * 2
            : dotsRow.implicitWidth)
    implicitHeight: root.count <= 1 ? 0 : Math.max(root.hitHeight, counterLabel.implicitHeight)
    visible: root.count > 1

    Row {
        id: dotsRow
        anchors.centerIn: parent
        spacing: root.dotSpacing
        visible: !root.counterMode

        Repeater {
            id: dotsRepeater
            model: root.counterMode ? 0 : Math.max(0, root.count)
            delegate: AbstractButton {
                id: dotButton
                required property int index
                readonly property bool isCurrent: dotButton.index === root.currentIndex
                objectName: root.objectName + "-dot-" + dotButton.index
                width: Math.max(dotButton.isCurrent ? root.activeCapsuleWidth : root.dotSize, 14)
                height: root.hitHeight
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.role: Accessible.PageTab
                Accessible.name: qsTr("%1 %2 of %3").arg(root.itemLabel).arg(dotButton.index + 1).arg(root.count)
                Accessible.checked: dotButton.isCurrent
                onClicked: root.selectRequested(dotButton.index)

                PunchiPointerCursor {}

                Rectangle {
                    anchors.centerIn: parent
                    width: dotButton.isCurrent ? root.activeCapsuleWidth : root.dotSize
                    height: root.dotSize
                    radius: height / 2
                    color: dotButton.isCurrent
                        ? root.activeColor
                        : (dotButton.hovered ? Qt.alpha(root.textColor, 0.55) : root.inactiveColor)

                    Behavior on width {
                        enabled: !root.reducedMotion && Kirigami.Units.shortDuration > 0
                        NumberAnimation {
                            duration: Kirigami.Units.shortDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: PunchiMotion.move
                        }
                    }

                    Behavior on color {
                        enabled: !root.reducedMotion && Kirigami.Units.shortDuration > 0
                        ColorAnimation { duration: Kirigami.Units.shortDuration }
                    }
                }
            }
        }
    }

    Label {
        id: counterLabel
        objectName: root.objectName + "-counter"
        anchors.centerIn: parent
        visible: root.counterMode
        text: qsTr("%1 of %2").arg(Math.min(Math.max(1, root.currentIndex + 1), Math.max(1, root.count))).arg(Math.max(0, root.count))
        font: Kirigami.Theme.smallFont
        color: root.textColor
        textFormat: Text.PlainText
        Accessible.name: qsTr("%1 %2 of %3").arg(root.itemLabel).arg(root.currentIndex + 1).arg(root.count)
    }
}
