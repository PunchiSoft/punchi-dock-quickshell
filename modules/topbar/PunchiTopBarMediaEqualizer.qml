// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiAudioEqualizerPolicy.js" as EqPolicy

// Compact 6-band playback equalizer for Clock Balloon -> Media.
// Supports 4 configurable slider color styles (plasma, gradient, level, custom),
// center-zero bipolar tracks, wheel +/-0.5 dB steps, double/middle-click reset,
// and honest auto-bypass status banners for unsupported output modes.
PunchiTopBarSection {
    id: root
    objectName: "clockMediaEqualizerSection"

    property var equalizer: null
    property var audio: null
    property var outputsService: null
    property bool showOutputSelector: true
    property bool outputShownAbove: false
    property bool reducedMotion: false
    signal audioSettingsRequested()
    readonly property bool hasInlineOutput: root.showOutputSelector
        && !!(root.outputsService && root.outputsService.outputs && root.outputsService.outputs.length > 0)
    readonly property bool wideControls: root.width === 0
        || root.width >= (root.hasInlineOutput ? 620 : 540)
    // Keep the compact height independent of the allocated height. Only the
    // tracks share spare space, so playback and preset controls stay put.
    readonly property int minimumTrackHeight: 84
    readonly property int eqTrackHeight: Math.max(minimumTrackHeight,
        Math.floor(tracks.height - tracks.captionSpace))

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
    readonly property bool eqActive: root.eqEnabled && root.eqAvailable && !!root.equalizer.active
    readonly property bool bodyVisible: root.eqAvailable || root.statusNoticeText.length > 0
    readonly property string unavailableReason: root.equalizer ? String(root.equalizer.unavailableReason || "") : ""
    readonly property string unsupportedModeLabel: root.equalizer ? String(root.equalizer.unsupportedModeLabel || "") : ""
    readonly property string activePreset: root.equalizer ? String(root.equalizer.preset || "flat") : "flat"
    readonly property string soundMode: root.equalizer && root.equalizer.soundMode
        ? String(root.equalizer.soundMode) : EqPolicy.defaultSoundMode
    readonly property int intensity: root.equalizer && root.equalizer.intensity !== undefined
        ? Number(root.equalizer.intensity) : EqPolicy.defaultIntensity
    readonly property bool soundModeAvailable: !!(root.equalizer && root.equalizer.soundModeAvailable)
    readonly property bool hasActiveSoundMode: root.soundMode !== "off"
    readonly property bool soundModeFallbackActive: root.eqActive && root.hasActiveSoundMode
        && !root.soundModeAvailable && root.equalizer.headroomVerified
    readonly property bool modeApplied: root.eqActive && root.hasActiveSoundMode
        && root.equalizer.activeSoundMode === root.soundMode
    readonly property string modeHintText: {
        if (root.soundMode === "auto") return qsTr("Adapts the effect to your audio output.")
        if (root.soundMode === "music") return qsTr("Adds presence to the rhythm while keeping vocals clear.")
        if (root.soundMode === "cinema") return qsTr("Brings dialogue forward during sound effects.")
        if (root.soundMode === "games") return qsTr("Emphasizes footsteps and environmental sounds.")
        if (root.soundMode === "voice") return qsTr("Makes conversations clearer.")
        if (root.soundMode === "night") return qsTr("Softens sudden changes in volume.")
        return qsTr("Only the equalizer is applied.")
    }
    readonly property var activeGains: root.equalizer && Array.isArray(root.equalizer.gains)
        ? root.equalizer.gains : EqPolicy.flatGains()
    readonly property real preampDb: root.equalizer ? Number(root.equalizer.preampDb || 0) : 0
    readonly property bool compactHeaderStatus: root.width > 0
        && (root.width < 460 || (root.hasInlineOutput && root.wideControls && root.width < 760))
    readonly property bool showPreampStatus: root.eqActive && root.equalizer
        && (root.equalizer.headroomVerified || root.modeApplied)
    readonly property real headerPillHeight: Math.max(
        22, Math.max(Kirigami.Units.iconSizes.small, preampReadout.implicitHeight) + 4)
    readonly property string outputName: root.equalizer ? String(root.equalizer.targetDescription || "") : ""
    function formatSignedDb(value: real): string {
        const rounded = Math.round(Number(value) * 10) / 10
        const absText = Math.abs(rounded).toLocaleString(Qt.locale(), "f", 1)
        return rounded < 0 ? "\u2212" + absText : absText
    }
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
        { id: "pop", label: qsTr("Pop") },
        { id: "electronic", label: qsTr("Electronic") },
        { id: "hiphop", label: qsTr("Hip-hop") },
        { id: "jazz", label: qsTr("Jazz") },
        { id: "classical", label: qsTr("Classical") },
        { id: "acoustic", label: qsTr("Acoustic") },
        { id: "lessBass", label: qsTr("Less bass") },
        { id: "lessTreble", label: qsTr("Less treble") },
        { id: "custom",   label: qsTr("Custom") }
    ]

    readonly property var soundModeOptions: [
        { id: "auto",   label: qsTr("Auto") },
        { id: "music",  label: qsTr("Music") },
        { id: "cinema", label: qsTr("Cinema") },
        { id: "games",  label: qsTr("Games") },
        { id: "voice",  label: qsTr("Voice") },
        { id: "night",  label: qsTr("Night") }
    ]

    function soundModeLabel(modeId: string): string {
        for (let i = 0; i < soundModeOptions.length; ++i)
            if (soundModeOptions[i].id === modeId)
                return soundModeOptions[i].label
        return qsTr("Off")
    }

    function soundModeIndex(modeId: string): int {
        for (let i = 0; i < soundModeOptions.length; ++i)
            if (soundModeOptions[i].id === modeId)
                return i
        return 0
    }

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

    // Unified two-row control grid:
    // Row 0: PunchiSound title, master switch & DSP pill | Audio output selector
    // Row 1: Presets & Reset                             | Sound mode switch & combo
    // Both right-hand labels share column 1 and both right-hand combos share
    // column 3 with identical width and right-edge alignment.
    GridLayout {
        id: controlsHeaderGrid
        Layout.fillWidth: true
        columns: root.wideControls ? 4 : 3
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        RowLayout {
            id: header
            Layout.row: 0
            Layout.column: 0
            Layout.columnSpan: root.wideControls ? 1 : 3
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: Math.max(powerSwitch.implicitHeight, outputCombo.implicitHeight, root.headerPillHeight)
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
                objectName: "clockMediaEqBrandLabel"
                text: "PunchiSound"
                font.weight: Font.Bold
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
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

            // Unified DSP protection pill: pairs live-verified limiter shield
            // with static preamp headroom compensation in one calm green chip.
            Rectangle {
                id: headerDspPill
                objectName: "clockMediaEqHeaderStatusPill"
                visible: root.modeApplied || root.showPreampStatus
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.12)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.28)
                implicitWidth: headerDspRow.implicitWidth + Kirigami.Units.smallSpacing * 2.5
                implicitHeight: Math.max(root.headerPillHeight, headerDspRow.implicitHeight + 4)

                RowLayout {
                    id: headerDspRow
                    anchors.centerIn: parent
                    spacing: 5

                    RowLayout {
                        id: limiterShield
                        objectName: "clockMediaEqLimiterShield"
                        visible: root.modeApplied
                        spacing: 4
                        HoverHandler { id: shieldHover; blocking: false }
                        PunchiBalloonTooltip {
                            id: shieldTip
                            objectName: "clockMediaEqLimiterTooltip"
                            targetItem: limiterShield
                            preferredEdge: "top"
                            text: qsTr("Automatically adjusts audio levels to reduce distortion while preserving clarity.")
                            visible: limiterShield.visible && shieldHover.hovered
                        }

                        Kirigami.Icon {
                            source: "security-high-symbolic"
                            fallback: "emblem-checked"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            isMask: true
                            color: Kirigami.Theme.positiveTextColor
                            Accessible.ignored: true
                        }

                        Label {
                            id: reductionLabel
                            objectName: "clockMediaEqReduction"
                            visible: !root.compactHeaderStatus
                            Accessible.description: shieldTip.text
                            readonly property real reduction: root.modeApplied ? Number(root.equalizer.reductionDb || 0) : 0
                            readonly property string idleText: qsTr("Smart anti-clipping")
                            readonly property string reductionText: qsTr("Anti-clipping · −%1 dB")
                            readonly property real reservedWidth: Math.ceil(Math.max(
                                idleMetrics.advanceWidth, activeMetrics.advanceWidth))
                            Layout.preferredWidth: reductionLabel.reservedWidth
                            Layout.minimumWidth: reductionLabel.reservedWidth
                            Layout.maximumWidth: reductionLabel.reservedWidth
                            horizontalAlignment: Text.AlignRight
                            text: reduction > 0 ? reductionText.arg(reduction.toLocaleString(Qt.locale(), "f", 1)) : idleText
                            TextMetrics { id: idleMetrics; font: reductionLabel.font; text: reductionLabel.idleText }
                            TextMetrics { id: activeMetrics; font: reductionLabel.font; text: reductionLabel.reductionText.arg("88.8") }
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.positiveTextColor
                            textFormat: Text.PlainText
                        }
                    }

                    Rectangle {
                        visible: limiterShield.visible && preampReadout.visible && !root.compactHeaderStatus
                        implicitWidth: 3
                        implicitHeight: 3
                        radius: 1.5
                        color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.55)
                        Accessible.ignored: true
                    }

                    Kirigami.Icon {
                        objectName: "clockMediaEqPreampShieldIcon"
                        visible: !root.modeApplied && root.showPreampStatus
                        source: "security-high-symbolic"
                        fallback: "emblem-checked"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        isMask: true
                        color: Kirigami.Theme.positiveTextColor
                        Accessible.ignored: true
                    }

                    Label {
                        id: preampReadout
                        objectName: "clockMediaEqPreampReadout"
                        visible: root.showPreampStatus
                        readonly property string formattedDb: root.formatSignedDb(root.preampDb)
                        text: (root.modeApplied || root.compactHeaderStatus)
                            ? qsTr("%1 dB").arg(formattedDb)
                            : qsTr("Auto adjustment %1 dB").arg(formattedDb)
                        font.family: Kirigami.Theme.smallFont.family
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.features: ({ "tnum": 1 })
                        color: Kirigami.Theme.positiveTextColor
                        textFormat: Text.PlainText
                        HoverHandler { id: preampHover; blocking: false }
                        PunchiBalloonTooltip {
                            objectName: "clockMediaEqPreampTooltip"
                            targetItem: preampReadout
                            preferredEdge: "top"
                            text: qsTr("Automatically lowers the overall level slightly to prevent distortion when boosting frequencies.")
                            visible: preampReadout.visible && preampHover.hovered
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            id: outputLabelRow
            visible: root.hasInlineOutput
            Layout.row: root.wideControls ? 0 : 1
            Layout.column: root.wideControls ? 1 : 0
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                objectName: "clockMediaOutputIcon"
                readonly property var device: root.outputsService?.activeOutput
                readonly property bool displayDevice: device?.transport === "hdmi" || device?.iconName === "video-display"
                source: displayDevice ? "video-display-symbolic" : String(device?.iconName || "audio-volume-high")
                fallback: displayDevice ? "monitor-symbolic" : "audio-volume-high"
                isMask: true
                color: Kirigami.Theme.highlightColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Layout.preferredWidth
                Accessible.ignored: true
            }

            Label {
                text: qsTranslate("PunchiTopBarClockMedia", "Audio output")
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.weight: Font.Bold
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
            }
        }

        Item {
            visible: root.hasInlineOutput
            Layout.row: root.wideControls ? 0 : 1
            Layout.column: root.wideControls ? 2 : 1
        }

        PunchiTopBarOutputCombo {
            id: outputCombo
            objectName: "clockMediaOutputToggle"
            visible: root.hasInlineOutput
            Layout.row: root.wideControls ? 0 : 1
            Layout.column: root.wideControls ? 3 : 2
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: !root.wideControls
            Layout.minimumWidth: 0
            Layout.preferredWidth: Kirigami.Units.gridUnit * 9.5
            Layout.maximumWidth: root.wideControls ? Kirigami.Units.gridUnit * 9.5 : Number.POSITIVE_INFINITY
            service: root.outputsService
            reducedMotion: root.reducedMotion
            Accessible.name: qsTranslate("PunchiTopBarClockMedia", "Select audio output")
            onSettingsRequested: root.audioSettingsRequested()
        }

        RowLayout {
            id: presetsRow
            visible: root.eqAvailable
            Layout.row: root.wideControls ? 1 : 2
            Layout.column: 0
            Layout.columnSpan: root.wideControls ? 1 : 3
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "waveform-symbolic"
                fallback: "view-media-equalizer"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                isMask: true
                color: Kirigami.Theme.highlightColor
                Accessible.ignored: true
            }

            Label {
                text: qsTr("Presets")
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.weight: Font.Bold
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
            }

            PunchiTopBarEqPresetCombo {
                id: presetCombo
                objectName: "clockMediaEqPresetCombo"
                Layout.fillWidth: false
                Layout.minimumWidth: 0
                Layout.preferredWidth: Kirigami.Units.gridUnit * 7.5
                Layout.maximumWidth: Kirigami.Units.gridUnit * 7.5
                enabled: root.eqAvailable && root.eqEnabled
                Kirigami.StyleHints.iconName: "tools-wizard-symbolic"
                Accessible.name: qsTr("Equalizer")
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
                display: AbstractButton.IconOnly
                icon.name: "edit-undo"
                icon.width: Kirigami.Units.iconSizes.small
                icon.height: Kirigami.Units.iconSizes.small
                Layout.preferredWidth: implicitHeight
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

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            id: soundModeLabelRow
            visible: root.eqAvailable
            Layout.row: root.wideControls ? 1 : 3
            Layout.column: root.wideControls ? 1 : 0
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                objectName: "clockMediaEqSoundModeIcon"
                source: "tools-wizard-symbolic"
                fallback: "preferences-desktop-effects"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                isMask: true
                color: Kirigami.Theme.highlightColor
                Accessible.ignored: true
            }

            Label {
                text: qsTr("Sound mode")
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.weight: Font.Bold
                color: Kirigami.Theme.textColor
                textFormat: Text.PlainText
            }
        }

        Switch {
            id: modeSwitch
            objectName: "clockMediaEqModeSwitch"
            visible: root.eqAvailable
            Layout.row: root.wideControls ? 1 : 3
            Layout.column: root.wideControls ? 2 : 1
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            checked: root.hasActiveSoundMode
            enabled: root.eqAvailable && root.eqEnabled && (root.soundModeAvailable || checked)
            Accessible.name: qsTr("Sound mode")
            PunchiPointerCursor {}
            onToggled: if (root.equalizer) root.equalizer.setSoundModeEnabled(checked)
        }

        ComboBox {
            id: soundModeCombo
            objectName: "clockMediaEqSoundModeCombo"
            visible: root.eqAvailable
            Layout.row: root.wideControls ? 1 : 3
            Layout.column: root.wideControls ? 3 : 2
            Layout.fillWidth: !root.wideControls
            Layout.minimumWidth: 0
            Layout.preferredWidth: Kirigami.Units.gridUnit * 9.5
            Layout.maximumWidth: root.wideControls ? Kirigami.Units.gridUnit * 9.5 : Number.POSITIVE_INFINITY
            enabled: root.eqAvailable && root.eqEnabled && root.soundModeAvailable && root.hasActiveSoundMode
            Accessible.name: qsTr("Sound mode")
            PunchiPointerCursor {}
            model: root.soundModeOptions.map(option => option.label)
            currentIndex: root.hasActiveSoundMode ? root.soundModeIndex(root.soundMode) : -1
            displayText: root.hasActiveSoundMode ? currentText : qsTr("Off")
            onActivated: function(index) {
                if (root.equalizer && typeof root.equalizer.setSoundMode === "function"
                        && index >= 0 && index < root.soundModeOptions.length)
                    root.equalizer.setSoundMode(root.soundModeOptions[index].id)
            }
        }
    }

    // Keep the saved curve in place while bypassed. Output volume remains independent.
    ColumnLayout {
        id: eqBody
        Layout.fillHeight: root.eqAvailable
        objectName: "clockMediaEqBody"
        visible: root.bodyVisible
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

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

        Label {
            id: modeHintLabel
            objectName: "clockMediaEqModeHint"
            visible: root.eqAvailable && (!root.eqEnabled || !root.hasActiveSoundMode
                || (root.modeApplied && root.intensity > 0))
            Layout.fillWidth: true
            text: root.eqEnabled ? root.modeHintText : "PunchiSound · " + qsTr("Off")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }

        // Honest inline fallback notice when a requested mode is unavailable while EQ runs.
        RowLayout {
            objectName: "clockMediaEqModeFallbackNotice"
            visible: root.soundModeFallbackActive
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "dialog-warning-symbolic"
                fallback: "emblem-warning"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                isMask: true
                color: Kirigami.Theme.neutralTextColor
                Accessible.ignored: true
            }

            Label {
                Layout.fillWidth: true
                text: qsTr("Sound mode is unavailable. Only the equalizer is active.")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.textColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }

        // Left dB scale (+12, +6, 0, -6, -12) paired with full-width horizontal guide lines
        // and 6 evenly distributed vertical bipolar sliders.
        RowLayout {
            id: tracks
            objectName: "clockMediaEqTracks"
            // Reserve the value, label and unit rows, including the mute button
            // and the three gaps shared by all the vertical controls.
            readonly property int captionSpace: Math.ceil(valueLabel.implicitHeight)
                + Math.ceil(unitLabel.implicitHeight)
                + Math.max(18, Kirigami.Units.iconSizes.small) + 12
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.minimumTrackHeight + captionSpace
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4

                Label {
                    id: valueLabel
                    text: "dB"
                    font: Kirigami.Theme.smallFont
                    color: Qt.alpha(Kirigami.Theme.disabledTextColor, 0.75)
                    Layout.alignment: Qt.AlignRight
                    textFormat: Text.PlainText
                }

                Item {
                    id: dbScaleTrack
                    implicitWidth: 28
                    implicitHeight: root.eqTrackHeight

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
                    id: unitLabel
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
                Layout.alignment: Qt.AlignTop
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
                    reducedMotion: root.reducedMotion
                    trackHeight: root.eqTrackHeight
                    activeGains: root.activeGains
                    equalizer: root.equalizer
                    colorMode: root.colorMode
                    eqAvailable: root.eqAvailable
                    eqEnabled: root.eqEnabled
                    bandTipColor: root.bandTipColor
                }
            }

            // Thin vertical divider separating the 6 EQ bands from the Intensity control
            Rectangle {
                Layout.fillHeight: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                implicitWidth: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
            }

            PunchiTopBarEqIntensity {
                trackHeight: root.eqTrackHeight
                equalizer: root.equalizer
                activeMode: root.hasActiveSoundMode
                controlsEnabled: root.eqAvailable && root.eqEnabled && root.soundModeAvailable
                intensity: root.intensity
            }

            // Thin vertical divider separating Intensity from the real output volume control
            Rectangle {
                visible: root.audioReady
                Layout.fillHeight: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                implicitWidth: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
            }

            PunchiTopBarEqVolume {
                trackHeight: root.eqTrackHeight
                audio: root.audio
                volumeAccentColor: root.volumeAccentColor
            }
        }

        // Active output caption
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            visible: !root.outputShownAbove && root.outputName.length > 0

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
                text: !root.eqEnabled || !root.eqAvailable ? root.outputName
                    : qsTr("Applies to %1. Switching the media player does not change the audio output.")
                    .arg(root.outputName)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }
    }
}
