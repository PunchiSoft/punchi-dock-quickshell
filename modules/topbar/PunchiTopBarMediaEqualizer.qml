// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiAudioEqualizerPolicy.js" as EqPolicy

// Compact collapsible 6-band playback equalizer for Clock Balloon -> Media.
// Supports 4 configurable slider color styles (plasma, gradient, level, custom),
// center-zero bipolar tracks, wheel +/-0.5 dB steps, double/middle-click reset,
// and honest auto-bypass status banners for unsupported output modes.
PunchiTopBarSection {
    id: root
    objectName: "clockMediaEqualizerSection"

    property var equalizer: null
    property var audio: null
    property bool reducedMotion: false

    readonly property bool audioReady: !!(root.audio && root.audio.ready)
    readonly property int audioMaxPercent: root.audioReady
        ? Math.max(100, Number(root.audio.maximumPercent || 100)) : 100

    function volumeAccentColor(percent: real, muted: bool): color {
        if (muted || percent <= 0)
            return Kirigami.Theme.disabledTextColor
        if (percent <= 100)
            return Kirigami.Theme.highlightColor
        const overNorm = Math.min(1.0, (percent - 100.0) / Math.max(1.0, root.audioMaxPercent - 100.0))
        return root.lerpColor(Kirigami.Theme.neutralTextColor, Kirigami.Theme.negativeTextColor, overNorm)
    }

    readonly property bool eqAvailable: !!(root.equalizer && root.equalizer.available)
    readonly property bool eqEnabled: !!(root.equalizer && root.equalizer.eqEnabled)
    readonly property bool eqActive: !!(root.equalizer && root.equalizer.active)
    readonly property bool bodyVisible: (root.eqEnabled && root.eqAvailable) || root.statusNoticeText.length > 0
    readonly property string unavailableReason: root.equalizer ? String(root.equalizer.unavailableReason || "") : ""
    readonly property string unsupportedModeLabel: root.equalizer ? String(root.equalizer.unsupportedModeLabel || "") : ""
    readonly property string activePreset: root.equalizer ? String(root.equalizer.preset || "flat") : "flat"
    readonly property var activeGains: root.equalizer && Array.isArray(root.equalizer.gains)
        ? root.equalizer.gains : EqPolicy.flatGains()
    readonly property real preampDb: root.equalizer ? Number(root.equalizer.preampDb || 0) : 0
    readonly property string outputName: root.equalizer ? String(root.equalizer.targetDescription || "") : ""
    readonly property string colorMode: root.equalizer ? String(root.equalizer.colorMode || "gradient") : "gradient"
    readonly property color customColor: root.equalizer && EqPolicy.validHexColor(root.equalizer.customColor)
        ? root.equalizer.customColor : Kirigami.Theme.highlightColor

    readonly property string statusNoticeText: {
        if (root.unavailableReason === "external-eq")
            return qsTr("Another equalizer is already active. Turn it off first to use this one.")
        if (root.unavailableReason === "unsupported-mode") {
            if (root.unsupportedModeLabel === "HFP/HSP")
                return qsTr("Paused during a call.")
            return qsTr("Paused because the current audio mode (%1) is not supported.")
                .arg(root.unsupportedModeLabel)
        }
        if (root.unavailableReason === "no-output")
            return qsTr("No compatible audio output is available right now.")
        return ""
    }

    readonly property var presetOptions: [
        { id: "flat",     label: qsTr("Flat") },
        { id: "powerful", label: qsTr("Powerful") },
        { id: "bass",     label: qsTr("Bass Boost") },
        { id: "vocal",    label: qsTr("Vocal") },
        { id: "rock",     label: qsTr("Rock") },
        { id: "soft",     label: qsTr("Soft") },
        { id: "custom",   label: qsTr("Custom") }
    ]

    function presetLabel(presetId: string): string {
        for (let i = 0; i < presetOptions.length; ++i)
            if (presetOptions[i].id === presetId)
                return presetOptions[i].label
        return qsTr("Custom")
    }

    function presetIndex(presetId: string): int {
        for (let i = 0; i < presetOptions.length; ++i)
            if (presetOptions[i].id === presetId)
                return i
        return 0
    }

    function lerpColor(c1: color, c2: color, t: real): color {
        return Qt.rgba(
            c1.r + (c2.r - c1.r) * t,
            c1.g + (c2.g - c1.g) * t,
            c1.b + (c2.b - c1.b) * t,
            1.0)
    }

    function bandTipColor(gainDb: real, controlsEnabled: bool): color {
        if (!controlsEnabled)
            return Kirigami.Theme.disabledTextColor
        const absVal = Math.abs(gainDb)
        if (root.colorMode === "plasma")
            return absVal >= 0.5 ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
        if (root.colorMode === "custom")
            return absVal >= 0.5 ? root.customColor : Kirigami.Theme.disabledTextColor
        if (root.colorMode === "level") {
            if (absVal >= 8.0) return Kirigami.Theme.negativeTextColor
            if (absVal >= 3.5) return Kirigami.Theme.neutralTextColor
            if (absVal >= 0.5) return Kirigami.Theme.highlightColor
            return Kirigami.Theme.disabledTextColor
        }
        // Default: continuous pro-audio gradient matching PunchiTopBarClockMedia spectrum.
        const norm = Math.min(1.0, absVal / 12.0)
        if (norm < 0.02)
            return Kirigami.Theme.disabledTextColor
        const scaled = norm * 3.0
        const idx = Math.min(2, Math.floor(scaled))
        const frac = scaled - idx
        const c1 = idx === 0 ? Kirigami.Theme.highlightColor
            : (idx === 1 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.neutralTextColor)
        const c2 = idx === 0 ? Kirigami.Theme.positiveTextColor
            : (idx === 1 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.negativeTextColor)
        return root.lerpColor(c1, c2, frac)
    }

    Layout.fillWidth: true
    padding: Kirigami.Units.mediumSpacing
    spacing: Kirigami.Units.smallSpacing

    // Header row: equalizer icon, title, active preset chip, preamp readout, single power Switch.
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "view-media-equalizer"
            fallback: "audio-volume-high-symbolic"
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            isMask: true
            color: root.eqActive ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            text: qsTr("Equalizer")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
        }

        Rectangle {
            visible: root.eqEnabled && root.eqAvailable
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            implicitWidth: presetChipLabel.implicitWidth + Kirigami.Units.smallSpacing * 2
            implicitHeight: presetChipLabel.implicitHeight + 4
            Label {
                id: presetChipLabel
                anchors.centerIn: parent
                text: root.presetLabel(root.activePreset)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
            }
        }

        Item { Layout.fillWidth: true }

        Label {
            id: preampReadout
            objectName: "clockMediaEqPreampReadout"
            visible: root.eqActive && root.equalizer.headroomVerified
            text: root.preampDb < -0.05
                ? qsTr("%1 dB").arg(EqPolicy.formatDb(root.preampDb))
                : "0.0 dB"
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            textFormat: Text.PlainText
            HoverHandler { id: preampHover; blocking: false }
            PunchiBalloonTooltip {
                objectName: "clockMediaEqPreampTooltip"
                targetItem: preampReadout
                text: qsTr("Automatically lowers the overall level slightly to prevent distortion when boosting frequencies.")
                visible: preampReadout.visible && preampHover.hovered
            }
        }

        Switch {
            id: powerSwitch
            objectName: "clockMediaEqPowerSwitch"
            enabled: root.eqAvailable
            checked: root.eqEnabled && root.eqAvailable
            Accessible.name: qsTr("Enable equalizer")
            PunchiPointerCursor {}
            onToggled: if (root.equalizer) root.equalizer.setEnabled(checked)
            PunchiBalloonTooltip {
                objectName: "clockMediaEqPowerTooltip"
                targetItem: powerSwitch
                text: powerSwitch.Accessible.name
                textFormat: Text.PlainText
                visible: powerSwitch.hovered && !powerSwitch.pressed
            }
        }
    }

    // Body: visible directly while EQ is ON (or when an inline status notice needs attention).
    ColumnLayout {
        id: eqBody
        objectName: "clockMediaEqBody"
        visible: root.bodyVisible
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
        }

        Label {
            objectName: "clockMediaEqStatusNotice"
            visible: root.statusNoticeText.length > 0
            Layout.fillWidth: true
            text: root.statusNoticeText
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Label {
                text: qsTr("Preset")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                textFormat: Text.PlainText
            }

            ComboBox {
                id: presetCombo
                objectName: "clockMediaEqPresetCombo"
                Layout.fillWidth: true
                enabled: root.eqAvailable && root.eqEnabled
                Accessible.name: qsTr("Preset")
                PunchiPointerCursor {}
                model: root.presetOptions.map(option => option.label)
                currentIndex: root.presetIndex(root.activePreset)
                onActivated: function(index) {
                    if (root.equalizer && index >= 0 && index < root.presetOptions.length)
                        root.equalizer.setPreset(root.presetOptions[index].id)
                }
            }

            Button {
                id: resetButton
                objectName: "clockMediaEqResetButton"
                text: qsTr("Reset")
                enabled: root.eqAvailable && root.eqEnabled
                Accessible.name: qsTr("Reset equalizer to flat")
                PunchiPointerCursor {}
                onClicked: if (root.equalizer) root.equalizer.resetFlat()
                PunchiBalloonTooltip {
                    objectName: "clockMediaEqResetTooltip"
                    targetItem: resetButton
                    text: resetButton.Accessible.name
                    textFormat: Text.PlainText
                    visible: resetButton.hovered && !resetButton.pressed && resetButton.enabled
                }
            }
        }

        // Left dB scale (+12, +6, 0, -6, -12) paired with full-width horizontal guide lines
        // and 6 evenly distributed vertical bipolar sliders.
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            // dB scale column aligned with the 108 px slider track
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4

                Label {
                    text: "dB"
                    font: Kirigami.Theme.smallFont
                    color: Qt.alpha(Kirigami.Theme.disabledTextColor, 0.75)
                    Layout.alignment: Qt.AlignRight
                    textFormat: Text.PlainText
                }

                Item {
                    id: dbScaleTrack
                    implicitWidth: 28
                    implicitHeight: 108

                    Repeater {
                        model: [
                            { label: "+12", pos: 0.00, zero: false },
                            { label: "+6",  pos: 0.25, zero: false },
                            { label: "0",   pos: 0.50, zero: true  },
                            { label: "-6",  pos: 0.75, zero: false },
                            { label: "-12", pos: 1.00, zero: false }
                        ]
                        delegate: Label {
                            required property var modelData
                            anchors.right: parent.right
                            y: Math.round(7 + modelData.pos * (dbScaleTrack.height - 14) - height / 2)
                            text: modelData.label
                            font.pixelSize: Math.max(9, Math.round(Kirigami.Theme.smallFont.pixelSize * 0.9))
                            font.weight: modelData.zero ? Font.DemiBold : Font.Normal
                            color: modelData.zero
                                ? Qt.alpha(Kirigami.Theme.textColor, 0.75)
                                : Qt.alpha(Kirigami.Theme.disabledTextColor, 0.85)
                            textFormat: Text.PlainText
                        }
                    }
                }

                Label {
                    text: "Hz"
                    font: Kirigami.Theme.smallFont
                    color: Qt.alpha(Kirigami.Theme.disabledTextColor, 0.65)
                    Layout.alignment: Qt.AlignRight
                    textFormat: Text.PlainText
                }
            }

            // Full-width 6-band grid with pro-audio response curve & reference grid behind sliders
            Item {
                id: bandsPlotArea
                Layout.fillWidth: true
                implicitHeight: bandsRow.implicitHeight

                // Pro-audio EQ graph backdrop: horizontal dB grid (+12/+6/0/-6/-12) +
                // smooth Catmull-Rom frequency response curve with translucent 0 dB fill.
                // Repaints strictly on gain/color/size changes (zero timers, zero per-frame cost).
                PunchiTopBarEqCurve {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: Math.round(dbScaleTrack.y)
                    height: dbScaleTrack.height
                    gainsSnapshot: root.activeGains
                    modeSnapshot: root.colorMode
                    customSnapshot: root.customColor
                    activeSnapshot: root.eqAvailable && root.eqEnabled
                    bandTipColor: root.bandTipColor
                }

                PunchiTopBarEqBands {
                    id: bandsRow
                    activeGains: root.activeGains
                    equalizer: root.equalizer
                    colorMode: root.colorMode
                    eqAvailable: root.eqAvailable
                    eqEnabled: root.eqEnabled
                    bandTipColor: root.bandTipColor
                }
            }

            // Thin vertical divider separating the 6 EQ bands from the real output volume control
            Rectangle {
                visible: root.audioReady
                Layout.fillHeight: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                implicitWidth: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
            }

            PunchiTopBarEqVolume {
                audio: root.audio
                volumeAccentColor: root.volumeAccentColor
            }
        }

        // Active output caption
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            visible: root.outputName.length > 0

            Kirigami.Icon {
                source: "audio-speakers-symbolic"
                fallback: "audio-volume-high-symbolic"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                isMask: true
                color: Kirigami.Theme.disabledTextColor
                Accessible.ignored: true
            }

            Label {
                objectName: "clockMediaEqOutputLabel"
                Layout.fillWidth: true
                text: qsTr("Applies to %1. Switching the media player does not change the audio output.")
                    .arg(root.outputName)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }
    }
}
