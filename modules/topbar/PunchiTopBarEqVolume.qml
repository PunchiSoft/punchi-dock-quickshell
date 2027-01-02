// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Real PipeWire output volume column (respects KDE 150% boost when enabled,
// with 100% ceiling reference line and amber->red over-amplification color shift)
RowLayout {
    id: root
    required property var audio
    required property var volumeAccentColor
    property int trackHeight: 84
    readonly property bool audioReady: !!(root.audio && root.audio.ready)
    readonly property int audioPercent: root.audioReady ? Math.max(0, Number(root.audio.percent || 0)) : 0
    readonly property int audioMaxPercent: root.audioReady
        ? Math.max(100, Number(root.audio.maximumPercent || 100)) : 100
    readonly property bool audioMuted: !!(root.audioReady && root.audio.muted)
    readonly property bool audioBoosted: root.audioMaxPercent > 100
    readonly property string audioIconName: root.audioReady && root.audio.iconName
        ? String(root.audio.iconName)
        : (root.audioMuted ? "audio-volume-muted" : "audio-volume-high")

    objectName: "clockMediaEqVolumeSection"
    visible: root.audioReady
    Layout.alignment: Qt.AlignTop
    spacing: 4

    ColumnLayout {
        spacing: 4

        readonly property color volColor: root.volumeAccentColor(root.audioPercent, root.audioMuted)

        Label {
            objectName: "clockMediaEqVolumeValue"
            Layout.alignment: Qt.AlignHCenter
            text: root.audioMuted ? "0%" : (root.audioPercent + "%")
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            font.weight: root.audioPercent > 100 && !root.audioMuted ? Font.DemiBold : Font.Normal
            color: parent.volColor
            textFormat: Text.PlainText
        }

        Slider {
            id: volumeSlider
            objectName: "clockMediaEqVolumeSlider"
            Layout.alignment: Qt.AlignHCenter
            orientation: Qt.Vertical
            implicitWidth: 28
            implicitHeight: root.trackHeight
            from: 0
            to: root.audioMaxPercent
            stepSize: 1
            enabled: root.audioReady
            value: root.audioMuted ? 0 : Math.min(root.audioMaxPercent, root.audioPercent)
            Accessible.name: qsTranslate("PunchiTopBarMediaEqualizer", "Volume")
            Accessible.description: root.audioMuted ? qsTranslate("PunchiTopBarMediaEqualizer", "Mute") : (root.audioPercent + "%")

            PunchiPointerCursor {}

            PunchiBalloonTooltip {
                objectName: "clockMediaEqVolumeTooltip"
                targetItem: volumeSlider
                text: root.audioMuted
                    ? qsTranslate("PunchiTopBarMediaEqualizer", "Mute")
                    : (Math.round(volumeSlider.value) + "%")
                textFormat: Text.PlainText
                visible: (volumeSlider.hovered || volumeSlider.pressed) && root.audioReady
            }

            onPressedChanged: {
                if (!root.audio) return
                if (pressed)
                    root.audio.beginGesture()
                else
                    root.audio.endGesture()
            }

            onMoved: {
                if (root.audio)
                    root.audio.setPercent(Math.round(value))
            }

            WheelHandler {
                enabled: root.audioReady
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    if (!root.audio) return
                    const step = event.angleDelta.y > 0 ? 5 : -5
                    root.audio.setPercent(root.audioPercent + step)
                }
            }

            background: Item {
                id: volumeTrack
                implicitWidth: 28
                implicitHeight: root.trackHeight

                readonly property real ratio100: 100 / root.audioMaxPercent
                readonly property real startY: volumeSlider.topPadding + volumeSlider.handle.height / 2
                readonly property real travel: Math.max(0, volumeSlider.availableHeight - volumeSlider.handle.height)
                readonly property real y100: startY + travel * (1 - ratio100)
                readonly property real fillStart: startY + travel * volumeSlider.visualPosition
                readonly property real endY: startY + travel

                // A fixed scale keeps the color at each level independent of the thumb.
                Rectangle {
                    id: groove
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: volumeTrack.startY
                    width: 7
                    height: volumeTrack.travel
                    radius: width / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.13)
                }

                Item {
                    id: levelClip
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: volumeTrack.fillStart
                    width: groove.width
                    height: Math.max(0, volumeTrack.endY - y)
                    clip: true
                    visible: !root.audioMuted

                    Rectangle {
                        width: groove.width
                        height: groove.height
                        y: volumeTrack.startY - levelClip.y
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0; color: root.audioBoosted ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor }
                            GradientStop { position: (1 - volumeTrack.ratio100) * 0.84; color: root.audioBoosted ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor }
                            GradientStop { position: 1 - volumeTrack.ratio100; color: Kirigami.Theme.highlightColor }
                            GradientStop { position: 1; color: Kirigami.Theme.positiveTextColor }
                        }
                    }
                }

                Rectangle {
                    visible: root.audioBoosted
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: volumeTrack.startY
                    width: groove.width
                    height: volumeTrack.y100 - y
                    radius: width / 2
                    color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.16)
                }

                // Clear 100% ceiling reference tick when boost is enabled
                Rectangle {
                    visible: root.audioBoosted
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round(parent.y100)
                    width: 16
                    height: 1.5
                    color: root.audioPercent > 100 && !root.audioMuted
                        ? Kirigami.Theme.neutralTextColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.55)
                }
            }

            handle: Rectangle {
                x: Math.round((volumeSlider.width - width) / 2)
                y: Math.round(volumeSlider.topPadding
                    + volumeSlider.visualPosition * (volumeSlider.availableHeight - height))
                implicitWidth: volumeSlider.hovered || volumeSlider.pressed ? 16 : 14
                implicitHeight: implicitWidth
                radius: width / 2
                color: root.volumeAccentColor(volumeSlider.value, root.audioMuted)
                border.width: volumeSlider.activeFocus || volumeSlider.hovered || volumeSlider.pressed ? 2 : 1
                border.color: volumeSlider.activeFocus || volumeSlider.hovered || volumeSlider.pressed
                    ? Kirigami.Theme.textColor : Kirigami.Theme.backgroundColor
            }
        }

        Label {
            objectName: "clockMediaEqVolumeLabel"
            Layout.alignment: Qt.AlignHCenter
            text: qsTranslate("PunchiTopBarMediaEqualizer", "Volume")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            textFormat: Text.PlainText
        }

        AbstractButton {
            id: muteButton
            objectName: "clockMediaEqMuteButton"
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 22
            implicitHeight: 18
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.name: root.audioMuted ? qsTranslate("PunchiTopBarMediaEqualizer", "Unmute") : qsTranslate("PunchiTopBarMediaEqualizer", "Mute")
            Accessible.role: Accessible.Button
            PunchiPointerCursor {}
            onClicked: if (root.audio) root.audio.toggleMute()
            PunchiBalloonTooltip {
                objectName: "clockMediaEqMuteTooltip"
                targetItem: muteButton
                text: muteButton.Accessible.name
                textFormat: Text.PlainText
                visible: muteButton.hovered && !muteButton.pressed
            }
            contentItem: Kirigami.Icon {
                anchors.centerIn: parent
                source: root.audioIconName
                fallback: "audio-volume-high-symbolic"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                isMask: true
                color: root.audioMuted
                    ? Kirigami.Theme.disabledTextColor
                    : (root.audioPercent > 100
                        ? root.volumeAccentColor(root.audioPercent, false)
                        : Kirigami.Theme.textColor)
                Accessible.ignored: true
            }
        }
    }

    // Right-side volume scale ticks (150 / 100 / 50 / 0) aligned with the 108 px track
    ColumnLayout {
        Layout.alignment: Qt.AlignTop
        spacing: 4

        Label {
            text: "%"
            font: Kirigami.Theme.smallFont
            color: Qt.alpha(Kirigami.Theme.disabledTextColor, 0.75)
            Layout.alignment: Qt.AlignLeft
            textFormat: Text.PlainText
        }

        Item {
            id: volScaleTrack
            implicitWidth: 24
            implicitHeight: root.trackHeight

            readonly property var scaleMarks: root.audioBoosted
                ? [
                    { label: String(root.audioMaxPercent), pct: root.audioMaxPercent, ceiling: false, boost: true },
                    { label: "100", pct: 100, ceiling: true,  boost: false },
                    { label: "50",  pct: 50,  ceiling: false, boost: false },
                    { label: "0",   pct: 0,   ceiling: false, boost: false }
                ]
                : [
                    { label: "100", pct: 100, ceiling: true,  boost: false },
                    { label: "50",  pct: 50,  ceiling: false, boost: false },
                    { label: "0",   pct: 0,   ceiling: false, boost: false }
                ]

            Repeater {
                model: volScaleTrack.scaleMarks
                delegate: Label {
                    required property var modelData
                    anchors.left: volScaleTrack.left
                    readonly property real normPos: 1.0 - (modelData.pct / Math.max(100.0, root.audioMaxPercent))
                    y: Math.round(7 + normPos * (volScaleTrack.height - 14) - height / 2)
                    text: modelData.label
                    font.pixelSize: Math.max(9, Math.round(Kirigami.Theme.smallFont.pixelSize * 0.9))
                    font.weight: modelData.ceiling ? Font.DemiBold : Font.Normal
                    color: modelData.boost
                        ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.85)
                        : (modelData.ceiling
                            ? Qt.alpha(Kirigami.Theme.textColor, 0.75)
                            : Qt.alpha(Kirigami.Theme.disabledTextColor, 0.85))
                    textFormat: Text.PlainText
                }
            }
        }

        Item { implicitHeight: 18; implicitWidth: 1 }
    }
}
