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
    readonly property int audioPercent: root.audioReady ? Math.max(0, Number(root.audio.percent || 0)) : 0
    readonly property int audioMaxPercent: root.audioReady
        ? Math.max(100, Number(root.audio.maximumPercent || 100)) : 100
    readonly property bool audioMuted: !!(root.audioReady && root.audio.muted)
    readonly property bool audioBoosted: root.audioMaxPercent > 100
    readonly property string audioIconName: root.audioReady && root.audio.iconName
        ? String(root.audio.iconName)
        : (root.audioMuted ? "audio-volume-muted" : "audio-volume-high")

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
            visible: root.eqEnabled && root.eqAvailable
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
                Canvas {
                    id: eqCurveCanvas
                    objectName: "clockMediaEqCurveCanvas"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: Math.round(dbScaleTrack.y)
                    height: 108
                    z: 0
                    antialiasing: true
                    renderStrategy: Canvas.Cooperative

                    readonly property var gainsSnapshot: root.activeGains
                    readonly property string modeSnapshot: root.colorMode
                    readonly property color customSnapshot: root.customColor
                    readonly property bool activeSnapshot: root.eqAvailable && root.eqEnabled

                    onGainsSnapshotChanged: requestPaint()
                    onModeSnapshotChanged: requestPaint()
                    onCustomSnapshotChanged: requestPaint()
                    onActiveSnapshotChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        if (!ctx || width <= 0 || height <= 0)
                            return
                        ctx.clearRect(0, 0, width, height)

                        const padY = 7
                        const usableH = height - padY * 2
                        const zeroY = padY + usableH * 0.5
                        const txt = Kirigami.Theme.textColor

                        // 1. Subtle horizontal dB grid lines (+12, +6, 0, -6, -12)
                        const gridStops = [
                            { pos: 0.00, zero: false },
                            { pos: 0.25, zero: false },
                            { pos: 0.50, zero: true  },
                            { pos: 0.75, zero: false },
                            { pos: 1.00, zero: false }
                        ]
                        for (let g = 0; g < gridStops.length; ++g) {
                            const gy = Math.round(padY + gridStops[g].pos * usableH) + 0.5
                            ctx.beginPath()
                            ctx.moveTo(0, gy)
                            ctx.lineTo(width, gy)
                            ctx.lineWidth = gridStops[g].zero ? 1.2 : 1.0
                            ctx.strokeStyle = gridStops[g].zero
                                ? Qt.rgba(txt.r, txt.g, txt.b, 0.30)
                                : Qt.rgba(txt.r, txt.g, txt.b, 0.09)
                            ctx.stroke()
                        }

                        // 2. Compute smooth 6-band control points centered on each column
                        const n = EqPolicy.bandCount
                        const spacing = Kirigami.Units.smallSpacing
                        const cellW = (width - spacing * (n - 1)) / n
                        const pts = []
                        let maxAbs = 0
                        for (let i = 0; i < n; ++i) {
                            const gain = (gainsSnapshot && i < gainsSnapshot.length)
                                ? Number(gainsSnapshot[i]) : 0.0
                            maxAbs = Math.max(maxAbs, Math.abs(gain))
                            const px = i * (cellW + spacing) + cellW * 0.5
                            const norm = 0.5 - Math.max(-12, Math.min(12, gain)) / 24.0
                            const py = padY + norm * usableH
                            pts.push({ x: px, y: py })
                        }

                        // Extend curve gently to left/right edges for a continuous studio EQ graph
                        const allPts = [{ x: 0, y: pts[0].y }].concat(pts).concat([{ x: width, y: pts[n - 1].y }])

                        function traceCurve() {
                            ctx.moveTo(allPts[0].x, allPts[0].y)
                            for (let i = 0; i < allPts.length - 1; ++i) {
                                const p0 = allPts[Math.max(0, i - 1)]
                                const p1 = allPts[i]
                                const p2 = allPts[i + 1]
                                const p3 = allPts[Math.min(allPts.length - 1, i + 2)]
                                const cp1x = p1.x + (p2.x - p0.x) / 6.0
                                const cp1y = Math.max(padY, Math.min(height - padY, p1.y + (p2.y - p0.y) / 6.0))
                                const cp2x = p2.x - (p3.x - p1.x) / 6.0
                                const cp2y = Math.max(padY, Math.min(height - padY, p2.y - (p3.y - p1.y) / 6.0))
                                ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y)
                            }
                        }

                        const accent = modeSnapshot === "custom"
                            ? customSnapshot
                            : (modeSnapshot === "level"
                                ? root.bandTipColor(maxAbs, activeSnapshot)
                                : Kirigami.Theme.highlightColor)
                        const alphaScale = activeSnapshot ? 1.0 : 0.35

                        // 3. Translucent vertical gradient fill between the curve and 0 dB center line
                        if (maxAbs > 0.05) {
                            ctx.save()
                            ctx.beginPath()
                            traceCurve()
                            ctx.lineTo(width, zeroY)
                            ctx.lineTo(0, zeroY)
                            ctx.closePath()
                            const fillGrad = ctx.createLinearGradient(0, padY, 0, height - padY)
                            if (modeSnapshot === "gradient") {
                                const neg = Kirigami.Theme.negativeTextColor
                                const neu = Kirigami.Theme.neutralTextColor
                                const pos = Kirigami.Theme.positiveTextColor
                                const hi = Kirigami.Theme.highlightColor
                                fillGrad.addColorStop(0.00, Qt.rgba(neg.r, neg.g, neg.b, 0.28 * alphaScale))
                                fillGrad.addColorStop(0.24, Qt.rgba(neu.r, neu.g, neu.b, 0.22 * alphaScale))
                                fillGrad.addColorStop(0.40, Qt.rgba(pos.r, pos.g, pos.b, 0.16 * alphaScale))
                                fillGrad.addColorStop(0.50, Qt.rgba(hi.r,  hi.g,  hi.b,  0.04 * alphaScale))
                                fillGrad.addColorStop(0.60, Qt.rgba(pos.r, pos.g, pos.b, 0.16 * alphaScale))
                                fillGrad.addColorStop(0.76, Qt.rgba(neu.r, neu.g, neu.b, 0.22 * alphaScale))
                                fillGrad.addColorStop(1.00, Qt.rgba(neg.r, neg.g, neg.b, 0.28 * alphaScale))
                            } else {
                                fillGrad.addColorStop(0.00, Qt.rgba(accent.r, accent.g, accent.b, 0.26 * alphaScale))
                                fillGrad.addColorStop(0.50, Qt.rgba(accent.r, accent.g, accent.b, 0.04 * alphaScale))
                                fillGrad.addColorStop(1.00, Qt.rgba(accent.r, accent.g, accent.b, 0.26 * alphaScale))
                            }
                            ctx.fillStyle = fillGrad
                            ctx.fill()
                            ctx.restore()
                        }

                        // 4. Crisp anti-aliased response curve stroke
                        ctx.beginPath()
                        traceCurve()
                        ctx.lineWidth = activeSnapshot ? 1.8 : 1.2
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        if (modeSnapshot === "gradient") {
                            const strokeGrad = ctx.createLinearGradient(0, padY, 0, height - padY)
                            const neg = Kirigami.Theme.negativeTextColor
                            const neu = Kirigami.Theme.neutralTextColor
                            const pos = Kirigami.Theme.positiveTextColor
                            const hi = Kirigami.Theme.highlightColor
                            strokeGrad.addColorStop(0.00, Qt.rgba(neg.r, neg.g, neg.b, 0.85 * alphaScale))
                            strokeGrad.addColorStop(0.24, Qt.rgba(neu.r, neu.g, neu.b, 0.82 * alphaScale))
                            strokeGrad.addColorStop(0.40, Qt.rgba(pos.r, pos.g, pos.b, 0.78 * alphaScale))
                            strokeGrad.addColorStop(0.50, Qt.rgba(hi.r,  hi.g,  hi.b,  0.65 * alphaScale))
                            strokeGrad.addColorStop(0.60, Qt.rgba(pos.r, pos.g, pos.b, 0.78 * alphaScale))
                            strokeGrad.addColorStop(0.76, Qt.rgba(neu.r, neu.g, neu.b, 0.82 * alphaScale))
                            strokeGrad.addColorStop(1.00, Qt.rgba(neg.r, neg.g, neg.b, 0.85 * alphaScale))
                            ctx.strokeStyle = strokeGrad
                        } else {
                            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.80 * alphaScale)
                        }
                        ctx.stroke()
                    }
                }

                GridLayout {
                    id: bandsRow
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
                                Accessible.description: qsTr("%1 dB").arg(EqPolicy.formatDb(bandCol.gainValue))

                                PunchiPointerCursor {}

                                PunchiBalloonTooltip {
                                    objectName: "clockMediaEqBandTooltip-" + bandCol.index
                                    targetItem: bandSlider
                                    text: bandCol.modelData.unitLabel + " · "
                                        + qsTr("%1 dB").arg(EqPolicy.formatDb(bandCol.gainValue))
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

            // Real PipeWire output volume column (respects KDE 150% boost when enabled,
            // with 100% ceiling reference line and amber->red over-amplification color shift)
            RowLayout {
                id: volumeSection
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
                        implicitHeight: 108
                        from: 0
                        to: root.audioMaxPercent
                        stepSize: 1
                        enabled: root.audioReady
                        value: root.audioMuted ? 0 : Math.min(root.audioMaxPercent, root.audioPercent)
                        Accessible.name: qsTr("Volume")
                        Accessible.description: root.audioMuted ? qsTr("Mute") : (root.audioPercent + "%")

                        PunchiPointerCursor {}

                        PunchiBalloonTooltip {
                            objectName: "clockMediaEqVolumeTooltip"
                            targetItem: volumeSlider
                            text: root.audioMuted
                                ? qsTr("Mute")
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
                            implicitWidth: 28
                            implicitHeight: 108

                            readonly property real ratio100: 100.0 / Math.max(100.0, root.audioMaxPercent)
                            readonly property real y100: height * (1.0 - ratio100)
                            readonly property real fillRatio: root.audioMuted
                                ? 0.0 : Math.max(0.0, Math.min(1.0, volumeSlider.value / Math.max(100.0, root.audioMaxPercent)))

                            // Track groove
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 6
                                height: parent.height
                                radius: 3
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                            }

                            // Subtle danger-zone backdrop above 100% when KDE boost is active
                            Rectangle {
                                visible: root.audioBoosted
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 0
                                width: 6
                                height: parent.y100
                                radius: 3
                                color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.16)
                            }

                            // Normal 0..100% fill
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                readonly property real normalFillH: Math.min(parent.height * parent.fillRatio, parent.height - parent.y100)
                                y: parent.height - normalFillH
                                width: 6
                                height: Math.max(0, normalFillH)
                                radius: 3
                                color: root.audioMuted
                                    ? Kirigami.Theme.disabledTextColor
                                    : Kirigami.Theme.highlightColor
                            }

                            // Over-amplification (>100% to 150%) amber -> red gradient fill
                            Item {
                                id: boostClip
                                visible: root.audioBoosted && !root.audioMuted && volumeSlider.value > 100
                                anchors.horizontalCenter: parent.horizontalCenter
                                readonly property real boostH: Math.max(0, parent.height * parent.fillRatio - (parent.height - parent.y100))
                                y: parent.y100 - boostH
                                width: 6
                                height: boostH
                                clip: true

                                Rectangle {
                                    width: 6
                                    height: Math.max(1, volumeSlider.background.y100)
                                    y: -boostClip.y
                                    radius: 3
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Kirigami.Theme.negativeTextColor }
                                        GradientStop { position: 1.0; color: Kirigami.Theme.neutralTextColor }
                                    }
                                }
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

                    AbstractButton {
                        id: muteButton
                        objectName: "clockMediaEqMuteButton"
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 22
                        implicitHeight: 18
                        hoverEnabled: true
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: root.audioMuted ? qsTr("Unmute") : qsTr("Mute")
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
                        implicitHeight: 108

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
