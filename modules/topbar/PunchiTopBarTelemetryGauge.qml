// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// 270-degree radial telemetry gauge built with QtQuick.Shapes PathAngleArc
// and SpringAnimation (instant settle when reducedMotion is enabled).
Item {
    id: root
    property string title: ""
    property real value: -1
    property string subtitle: ""
    property color accentColor: Kirigami.Theme.highlightColor
    property bool reducedMotion: false

    readonly property bool hasReading: root.value >= 0
    readonly property real clampedValue: root.hasReading ? Math.max(0, Math.min(100, root.value)) : 0
    property real animatedValue: root.clampedValue

    objectName: "topBarTelemetryGauge"
    implicitWidth: Math.round(Kirigami.Units.gridUnit * 6.5)
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 7.2)

    onClampedValueChanged: {
        if (root.reducedMotion || Kirigami.Units.longDuration === 0) {
            needleSpring.stop()
            root.animatedValue = root.clampedValue
        } else {
            needleSpring.to = root.clampedValue
            if (!needleSpring.running)
                needleSpring.start()
        }
    }
    onReducedMotionChanged: {
        if (root.reducedMotion || Kirigami.Units.longDuration === 0) {
            needleSpring.stop()
            root.animatedValue = root.clampedValue
        }
    }

    SpringAnimation {
        id: needleSpring
        target: root
        property: "animatedValue"
        spring: 3.4
        damping: 0.42
        epsilon: 0.25
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Kirigami.Units.smallSpacing * 0.6)

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 5.0)
            Layout.preferredHeight: Layout.preferredWidth

            Shape {
                id: gaugeShape
                anchors.fill: parent
                readonly property real strokeWidth: Math.max(6, Math.round(Kirigami.Units.smallSpacing * 1.4))
                readonly property real radiusX: Math.max(4, (width - strokeWidth) / 2)
                readonly property real radiusY: Math.max(4, (height - strokeWidth) / 2)
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                    strokeWidth: gaugeShape.strokeWidth
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: gaugeShape.width / 2
                        centerY: gaugeShape.height / 2
                        radiusX: gaugeShape.radiusX
                        radiusY: gaugeShape.radiusY
                        startAngle: 135
                        sweepAngle: 270
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.hasReading
                        ? root.accentColor
                        : Qt.alpha(Kirigami.Theme.disabledTextColor, 0.3)
                    strokeWidth: gaugeShape.strokeWidth
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: gaugeShape.width / 2
                        centerY: gaugeShape.height / 2
                        radiusX: gaugeShape.radiusX
                        radiusY: gaugeShape.radiusY
                        startAngle: 135
                        sweepAngle: root.hasReading ? Math.max(0, Math.min(270, 270 * (root.animatedValue / 100))) : 0
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 1
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.hasReading ? qsTr("%1%").arg(Math.round(root.clampedValue)) : qsTr("—")
                    font.bold: true
                    color: root.hasReading ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.title
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    textFormat: Text.PlainText
                }
            }
        }

        Label {
            visible: root.subtitle.length > 0
            text: root.subtitle
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            Layout.fillWidth: true
            textFormat: Text.PlainText
        }
    }
}
