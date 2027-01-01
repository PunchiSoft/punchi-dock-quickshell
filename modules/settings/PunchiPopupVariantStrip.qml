// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../components/PunchiFanGeometry.js" as PunchiFanGeometry

// Passive 4-variant visual reference strip for Settings -> Popups.
// Strictly non-interactive (no click handlers or keyboard focus) so users do
// not mistake these miniatures for a global folder view-mode switch.
PunchiSettingsCardFrame {
    id: root
    objectName: "popupVariantStrip"

    // Empty string = all 4 views neutral and equally visible at rest.
    // Comma-separated mode tokens ("grid", "list,detail", "grid,list,detail", "fan").
    property string activeModes: ""
    property real popupScale: 1.0
    property int gridIconSize: 48
    property int listIconSize: 32
    property int fanIconSize: 48
    property int fanRowLimit: 6
    property real fanRowAngle: 1.3
    property bool motionEnabled: true

    readonly property bool hasSelection: root.activeModes.length > 0
    readonly property real miniBoxScale: 0.90
        + Math.max(0, Math.min(1, (root.popupScale - 0.80) / 0.50)) * 0.12
    readonly property int miniGridIconPx: Math.round(10
        + Math.max(0, Math.min(1, (root.gridIconSize - 24) / 72)) * 6)
    readonly property int miniListIconPx: Math.round(9
        + Math.max(0, Math.min(1, (root.listIconSize - 24) / 40)) * 5)
    readonly property int visibleFanRows: root.fanRowLimit <= 4 ? 3
        : (root.fanRowLimit <= 8 ? 4 : 5)
    readonly property int miniFanIconPx: Math.round((root.visibleFanRows === 5 ? 7 : 8)
        + Math.max(0, Math.min(1, (root.fanIconSize - 24) / 32))
            * (root.visibleFanRows === 5 ? 2.5 : 4))
    readonly property color barPrimaryColor: Qt.alpha(Kirigami.Theme.textColor, 0.42)
    readonly property color barSecondaryColor: Qt.alpha(Kirigami.Theme.disabledTextColor, 0.42)
    readonly property color cardBgColor: Kirigami.Theme.backgroundColor
    readonly property color cardBorderColor: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    readonly property var tileColors: ["#f87171", "#f472b6", "#4ade80", "#a78bfa", "#fcd34d", "#60a5fa"]
    readonly property var listColors: ["#fcd34d", "#4ade80", "#60a5fa"]
    readonly property var fanColors: ["#fcd34d", "#4ade80", "#f472b6", "#60a5fa", "#a78bfa"]
    readonly property var fanWidths: [26, 20, 30, 24, 18]

    function modeState(mode: string): string {
        if (!root.hasSelection) return "neutral"
        const tokens = root.activeModes.split(",")
        return tokens.indexOf(mode) >= 0 ? "true" : "false"
    }

    implicitHeight: gridLayout.implicitHeight + Kirigami.Units.largeSpacing * 2
    Accessible.name: qsTr("Popup view styles")

    GridLayout {
        id: gridLayout
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        columns: width >= Kirigami.Units.gridUnit * 22 ? 4 : 2
        columnSpacing: Kirigami.Units.smallSpacing * 1.5
        rowSpacing: Kirigami.Units.smallSpacing * 1.5

        component VariantTile: Rectangle {
            id: tile
            required property string mode
            required property string label
            default property alias stageContent: stage.data
            readonly property string activeState: root.modeState(tile.mode)
            readonly property bool highlighted: tile.activeState === "true"
            readonly property bool dimmed: tile.activeState === "false"
            objectName: "popupVariant_" + tile.mode
            Layout.fillWidth: true
            implicitHeight: tileColumn.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius * 1.4
            color: root.cardBgColor
            border.width: tile.highlighted ? 2 : 1
            border.color: tile.highlighted
                ? Kirigami.Theme.highlightColor : root.cardBorderColor
            opacity: tile.dimmed ? 0.42 : 1.0
            Accessible.ignored: true

            Behavior on opacity {
                enabled: root.motionEnabled
                NumberAnimation {
                    duration: 150
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: PunchiMotion.ease
                }
            }
            Behavior on border.color {
                enabled: root.motionEnabled
                ColorAnimation {
                    duration: 150
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: PunchiMotion.ease
                }
            }

            ColumnLayout {
                id: tileColumn
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Item {
                    id: stage
                    Layout.fillWidth: true
                    implicitHeight: 62
                    clip: true
                }
                Label {
                    Layout.fillWidth: true
                    text: tile.label
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                }
            }
        }

        // Grid: PunchiEntryButton grid=true (icon on top, centered label below)
        VariantTile {
            mode: "grid"
            label: qsTr("Grid")
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2)
                height: Math.max(0, parent.height - 2)
                radius: Kirigami.Units.cornerRadius
                color: Kirigami.Theme.alternateBackgroundColor
                border.width: 1
                border.color: root.cardBorderColor
                clip: true
                scale: root.miniBoxScale
                Behavior on scale {
                    enabled: root.motionEnabled
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: PunchiMotion.ease
                    }
                }
                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    columnSpacing: 6
                    rowSpacing: 5
                    Repeater {
                        model: 6
                        Column {
                            id: gridCell
                            required property int index
                            spacing: 2
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.miniGridIconPx
                                height: width
                                radius: 2
                                color: root.tileColors[gridCell.index]
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: gridCell.index % 2 === 0 ? 18 : 14
                                height: 3
                                radius: 1.5
                                color: root.barPrimaryColor
                            }
                        }
                    }
                }
            }
        }

        // List: PunchiEntryButton grid=false, detailed=false (listIconSize + 1 line + chevron)
        VariantTile {
            mode: "list"
            label: qsTr("List")
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2)
                height: Math.max(0, parent.height - 2)
                radius: Kirigami.Units.cornerRadius
                color: Kirigami.Theme.alternateBackgroundColor
                border.width: 1
                border.color: root.cardBorderColor
                clip: true
                scale: root.miniBoxScale
                Behavior on scale {
                    enabled: root.motionEnabled
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: PunchiMotion.ease
                    }
                }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    anchors.topMargin: 5
                    anchors.bottomMargin: 5
                    spacing: 4
                    Repeater {
                        model: 3
                        RowLayout {
                            id: listRow
                            required property int index
                            Layout.fillWidth: true
                            spacing: 5
                            Rectangle {
                                Layout.preferredWidth: root.miniListIconPx
                                Layout.preferredHeight: root.miniListIconPx
                                radius: 2
                                color: root.listColors[listRow.index]
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.maximumWidth: listRow.index === 0 ? 999 : (listRow.index === 1 ? 42 : 34)
                                Layout.preferredHeight: 4.5
                                radius: 2
                                color: root.barPrimaryColor
                            }
                            Item { Layout.fillWidth: listRow.index !== 0 }
                            Kirigami.Icon {
                                visible: listRow.index === 0
                                source: "go-next-symbolic"
                                isMask: true
                                color: Kirigami.Theme.disabledTextColor
                                Layout.preferredWidth: 10
                                Layout.preferredHeight: 10
                            }
                        }
                    }
                }
            }
        }

        // Detail: PunchiEntryButton grid=false, detailed=true (SAME listIconSize + 2 lines + chevron)
        VariantTile {
            mode: "detail"
            label: qsTr("Detail")
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2)
                height: Math.max(0, parent.height - 2)
                radius: Kirigami.Units.cornerRadius
                color: Kirigami.Theme.alternateBackgroundColor
                border.width: 1
                border.color: root.cardBorderColor
                clip: true
                scale: root.miniBoxScale
                Behavior on scale {
                    enabled: root.motionEnabled
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: PunchiMotion.ease
                    }
                }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    anchors.topMargin: 4
                    anchors.bottomMargin: 4
                    spacing: 4
                    Repeater {
                        model: 3
                        RowLayout {
                            id: detailRow
                            required property int index
                            Layout.fillWidth: true
                            spacing: 5
                            Rectangle {
                                Layout.preferredWidth: root.miniListIconPx
                                Layout.preferredHeight: root.miniListIconPx
                                radius: 2
                                color: root.listColors[detailRow.index]
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: detailRow.index === 0 ? 999
                                        : (detailRow.index === 1 ? 42 : 34)
                                    Layout.preferredHeight: 4.5
                                    radius: 2
                                    color: root.barPrimaryColor
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: detailRow.index === 0 ? 34
                                        : (detailRow.index === 1 ? 28 : 22)
                                    Layout.preferredHeight: 3
                                    radius: 1.5
                                    color: root.barSecondaryColor
                                }
                            }
                            Kirigami.Icon {
                                visible: detailRow.index === 0
                                source: "go-next-symbolic"
                                isMask: true
                                color: Kirigami.Theme.disabledTextColor
                                Layout.preferredWidth: 10
                                Layout.preferredHeight: 10
                            }
                        }
                    }
                }
            }
        }

        // Fan: PunchiFanRow.qml + PunchiFanGeometry.js (pill left, icon right, centered quadratic arc)
        VariantTile {
            mode: "fan"
            label: qsTr("Fan")
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2)
                height: Math.max(0, parent.height - 2)
                radius: Kirigami.Units.cornerRadius
                color: Kirigami.Theme.alternateBackgroundColor
                border.width: 1
                border.color: root.cardBorderColor
                clip: true
                Column {
                    anchors.centerIn: parent
                    spacing: root.visibleFanRows === 5 ? 2 : 3
                    Repeater {
                        model: root.visibleFanRows
                        Item {
                            id: fanRow
                            required property int index
                            readonly property int arcIndex: root.visibleFanRows - 1 - index
                            readonly property int visualSpan: Math.max(1, root.visibleFanRows - 1)
                            readonly property real norm: arcIndex / visualSpan
                            readonly property real leanDeg: PunchiFanGeometry.leanForIndex(
                                index, root.visibleFanRows, "bottom", root.fanRowAngle) * 1.4
                            readonly property real maxSag: 5.2
                            readonly property real dir: root.fanRowAngle < 0 ? -0.45 : 1.0
                            readonly property real scaleFactor: Math.abs(root.fanRowAngle)
                                / PunchiFanGeometry.rowArcStepDegrees
                            readonly property real shiftX: (maxSag * (0.3 * norm + 0.7 * norm * norm)
                                * scaleFactor * dir) - ((maxSag / 2) * scaleFactor * dir)
                            width: 46
                            height: Math.max(root.visibleFanRows === 5 ? 7 : 9, root.miniFanIconPx)
                            transform: [
                                Rotation {
                                    origin.x: fanRow.width - root.miniFanIconPx / 2
                                    origin.y: fanRow.height / 2
                                    angle: fanRow.leanDeg
                                },
                                Translate { x: fanRow.shiftX }
                            ]
                            Rectangle {
                                anchors.right: fanIconDot.left
                                anchors.rightMargin: 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.fanWidths[fanRow.arcIndex]
                                height: root.visibleFanRows === 5 ? 7 : 9
                                radius: height / 2
                                color: Qt.alpha(root.cardBgColor, 0.92)
                                border.width: 1
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.max(6, parent.width - 8)
                                    height: 2.5
                                    radius: 1.25
                                    color: root.barPrimaryColor
                                }
                            }
                            Rectangle {
                                id: fanIconDot
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.miniFanIconPx
                                height: width
                                radius: 2
                                color: root.fanColors[fanRow.arcIndex]
                            }
                        }
                    }
                }
            }
        }
    }
}
