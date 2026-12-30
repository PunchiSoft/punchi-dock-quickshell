// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiAudioEqualizerPolicy.js" as EqPolicy

GridLayout {
    id: root
    required property var equalizer
    required property var activeGains
    required property string colorMode
    required property bool eqAvailable
    required property bool eqEnabled
    required property var bandTipColor
    objectName: "clockMediaEqBandsRow"
    anchors.left: parent.left
    anchors.right: parent.right
    z: 1
    columns: EqPolicy.bandCount
    uniformCellWidths: true
    columnSpacing: Kirigami.Units.smallSpacing
    rowSpacing: 0

    Repeater {
        model: EqPolicy.bands
        delegate: ColumnLayout {
            id: bandCol
            required property int index
            required property var modelData

            readonly property real gainValue: root.activeGains && index < root.activeGains.length
                ? Number(root.activeGains[index]) : 0.0
            readonly property bool interactive: root.eqAvailable && root.eqEnabled
            readonly property color tipColor: root.bandTipColor(gainValue, interactive)

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.maximumWidth: Number.POSITIVE_INFINITY
            spacing: 4

            Label {
                objectName: "clockMediaEqBandValue-" + bandCol.index
                Layout.alignment: Qt.AlignHCenter
                text: EqPolicy.formatDb(bandCol.gainValue)
                font: Kirigami.Theme.smallFont
                color: bandCol.tipColor
                textFormat: Text.PlainText
            }

            Slider {
                id: bandSlider
                objectName: "clockMediaEqBandSlider-" + bandCol.index
                Layout.alignment: Qt.AlignHCenter
                orientation: Qt.Vertical
                implicitWidth: 28
                implicitHeight: 108
                from: EqPolicy.minGainDb
                to: EqPolicy.maxGainDb
                stepSize: EqPolicy.stepDb
                snapMode: Slider.SnapAlways
                enabled: bandCol.interactive
                value: bandCol.gainValue
                Accessible.name: bandCol.modelData.unitLabel
                Accessible.description: qsTranslate("PunchiTopBarMediaEqualizer", "%1 dB").arg(EqPolicy.formatDb(bandCol.gainValue))

                PunchiPointerCursor {}

                PunchiBalloonTooltip {
                    objectName: "clockMediaEqBandTooltip-" + bandCol.index
                    targetItem: bandSlider
                    text: bandCol.modelData.unitLabel + " · "
                        + qsTranslate("PunchiTopBarMediaEqualizer", "%1 dB").arg(EqPolicy.formatDb(bandCol.gainValue))
                    textFormat: Text.PlainText
                    visible: (bandSlider.hovered || bandSlider.pressed) && bandCol.interactive
                }

                onMoved: {
                    if (root.equalizer)
                        root.equalizer.setBandGain(bandCol.index, value)
                }

                WheelHandler {
                    enabled: bandCol.interactive
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(event) {
                        if (!root.equalizer) return
                        const delta = event.angleDelta.y > 0 ? EqPolicy.stepDb : -EqPolicy.stepDb
                        root.equalizer.setBandGain(bandCol.index, bandCol.gainValue + delta)
                    }
                }

                TapHandler {
                    enabled: bandCol.interactive
                    acceptedButtons: Qt.MiddleButton
                    onTapped: if (root.equalizer) root.equalizer.setBandGain(bandCol.index, 0.0)
                }

                TapHandler {
                    enabled: bandCol.interactive
                    acceptedButtons: Qt.LeftButton
                    onDoubleTapped: if (root.equalizer) root.equalizer.setBandGain(bandCol.index, 0.0)
                }

                background: Item {
                    implicitWidth: 28
                    implicitHeight: 108

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6
                        height: parent.height
                        radius: 3
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                    }

                    // Center 0 dB reference tick
                    Rectangle {
                        anchors.centerIn: parent
                        width: 14
                        height: 1
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
                    }

                    // Bipolar fill clipped from center 0 dB upward (+dB) or downward (-dB)
                    Item {
                        id: fillClip
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6
                        readonly property real normPct: Math.min(1.0, Math.abs(bandCol.gainValue) / 12.0) * 0.5
                        y: bandCol.gainValue >= 0
                            ? parent.height * (0.5 - normPct)
                            : parent.height * 0.5
                        height: parent.height * normPct
                        clip: true

                        Rectangle {
                            width: 6
                            height: bandSlider.background.height
                            y: -fillClip.y
                            radius: 3
                            opacity: bandCol.interactive ? 1.0 : 0.32
                            color: root.colorMode === "gradient" ? "transparent" : bandCol.tipColor
                            gradient: root.colorMode === "gradient" ? continuousGradient : null

                            Gradient {
                                id: continuousGradient
                                GradientStop { position: 0.00; color: Kirigami.Theme.negativeTextColor }
                                GradientStop { position: 0.22; color: Kirigami.Theme.neutralTextColor }
                                GradientStop { position: 0.38; color: Kirigami.Theme.positiveTextColor }
                                GradientStop { position: 0.50; color: Kirigami.Theme.highlightColor }
                                GradientStop { position: 0.62; color: Kirigami.Theme.positiveTextColor }
                                GradientStop { position: 0.78; color: Kirigami.Theme.neutralTextColor }
                                GradientStop { position: 1.00; color: Kirigami.Theme.negativeTextColor }
                            }
                        }
                    }
                }

                handle: Rectangle {
                    x: Math.round((bandSlider.width - width) / 2)
                    y: Math.round(bandSlider.topPadding
                        + bandSlider.visualPosition * (bandSlider.availableHeight - height))
                    implicitWidth: bandSlider.hovered || bandSlider.pressed ? 16 : 14
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: bandCol.tipColor
                    border.width: bandSlider.activeFocus || bandSlider.hovered || bandSlider.pressed ? 2 : 1
                    border.color: bandSlider.activeFocus || bandSlider.hovered || bandSlider.pressed
                        ? Kirigami.Theme.textColor : Kirigami.Theme.backgroundColor
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: bandCol.modelData.label
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }
        }
    }
}
