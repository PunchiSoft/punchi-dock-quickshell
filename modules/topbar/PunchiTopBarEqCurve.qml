// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami
import "../../config/PunchiAudioEqualizerPolicy.js" as EqPolicy

Canvas {
    id: root
    required property var gainsSnapshot
    required property string modeSnapshot
    required property color customSnapshot
    required property bool activeSnapshot
    required property var bandTipColor
    objectName: "clockMediaEqCurveCanvas"
    antialiasing: true
    renderStrategy: Canvas.Cooperative

    readonly property color themeTextColor: Kirigami.Theme.textColor
    readonly property color themeHighlightColor: Kirigami.Theme.highlightColor
    readonly property color themePositiveColor: Kirigami.Theme.positiveTextColor
    readonly property color themeNeutralColor: Kirigami.Theme.neutralTextColor
    readonly property color themeNegativeColor: Kirigami.Theme.negativeTextColor

    function schedulePaint(): void {
        if (root.visible && root.width > 0 && root.height > 0)
            Qt.callLater(root.requestPaint)
    }

    onGainsSnapshotChanged: root.schedulePaint()
    onModeSnapshotChanged: root.schedulePaint()
    onCustomSnapshotChanged: root.schedulePaint()
    onActiveSnapshotChanged: root.schedulePaint()
    onThemeTextColorChanged: root.schedulePaint()
    onThemeHighlightColorChanged: root.schedulePaint()
    onThemePositiveColorChanged: root.schedulePaint()
    onThemeNeutralColorChanged: root.schedulePaint()
    onThemeNegativeColorChanged: root.schedulePaint()
    onVisibleChanged: if (root.visible) root.schedulePaint()
    onWidthChanged: root.schedulePaint()
    onHeightChanged: root.schedulePaint()
    Component.onCompleted: root.schedulePaint()

    onPaint: {
        const ctx = getContext("2d")
        if (!ctx || width <= 0 || height <= 0)
            return
        ctx.reset()
        ctx.clearRect(0, 0, width, height)

        const padY = 7
        const usableH = height - padY * 2
        const zeroY = padY + usableH * 0.5
        const txt = root.themeTextColor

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

        const accent = !activeSnapshot ? root.themeTextColor : modeSnapshot === "custom"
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
            if (activeSnapshot && modeSnapshot === "gradient") {
                const neg = root.themeNegativeColor
                const neu = root.themeNeutralColor
                const pos = root.themePositiveColor
                const hi = root.themeHighlightColor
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
        if (activeSnapshot && modeSnapshot === "gradient") {
            const strokeGrad = ctx.createLinearGradient(0, padY, 0, height - padY)
            const neg = root.themeNegativeColor
            const neu = root.themeNeutralColor
            const pos = root.themePositiveColor
            const hi = root.themeHighlightColor
            strokeGrad.addColorStop(0.00, Qt.rgba(neg.r, neg.g, neg.b, 0.85 * alphaScale))
            strokeGrad.addColorStop(0.24, Qt.rgba(neu.r, neu.g, neu.b, 0.82 * alphaScale))
            strokeGrad.addColorStop(0.40, Qt.rgba(pos.r, pos.g, pos.b, 0.78 * alphaScale))
            strokeGrad.addColorStop(0.50, Qt.rgba(hi.r,  hi.g,  hi.b,  0.65 * alphaScale))
            strokeGrad.addColorStop(0.60, Qt.rgba(pos.r, pos.g, pos.b, 0.78 * alphaScale))
            strokeGrad.addColorStop(0.76, Qt.rgba(neu.r, neu.g, neu.b, 0.82 * alphaScale))
            strokeGrad.addColorStop(1.00, Qt.rgba(neg.r, neg.g, neg.b, 0.85 * alphaScale))
            ctx.strokeStyle = strokeGrad
        } else {
            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, activeSnapshot ? 0.80 : 0.45)
        }
        ctx.stroke()
    }
}
