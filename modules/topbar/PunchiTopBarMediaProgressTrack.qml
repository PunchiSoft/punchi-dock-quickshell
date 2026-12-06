// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

Item {
    id: root
    property real position: 0
    property bool playing: false
    property bool reducedMotion: false
    property bool mirrored: false
    property real handleClearance: 0
    property color activeColor: Kirigami.Theme.highlightColor
    property color inactiveColor: Qt.alpha(Kirigami.Theme.textColor, 0.22)
    readonly property real fraction: Number.isFinite(position) ? Math.max(0, Math.min(1, position)) : 0
    readonly property real activeExtent: Math.max(0, width * fraction - Math.max(0, handleClearance))
    readonly property real inactiveOffset: Math.min(width, width * fraction + Math.max(0, handleClearance))
    readonly property real wavelength: Kirigami.Units.gridUnit * 2
    readonly property int cycleDuration: Kirigami.Units.veryLongDuration * 3
    readonly property bool waveActive: visible && playing && !reducedMotion
        && cycleDuration > 0 && width > 0 && fraction > 0
    // Static cubic-Bezier wave geometry changes only on resize or theme metrics.
    // Analytical CurveRenderer smoothing avoids offscreen MSAA FBO overhead and
    // per-frame JS work while one render-thread XAnimator translates the wave.
    readonly property var waveGeometry: {
        if (width <= 0 || height <= 0 || wavelength <= 0)
            return ({points: [], svgPath: ""})
        const extent = width + wavelength * 2
        const quarter = wavelength / 4
        const quarters = Math.min(512, Math.max(4, Math.ceil(extent / quarter)))
        const midY = height / 2
        const amp = height / 4
        const points = [Qt.point(0, midY)]
        const cmds = ["M0," + midY.toFixed(3)]
        for (let q = 0; q < quarters; q++) {
            const x0 = q * quarter
            const x1 = (q + 1) * quarter
            const sign = (q % 4) < 2 ? 1 : -1
            const rising = (q % 2) === 0
            const y1 = rising ? midY + sign * amp : midY
            const cx1 = x0 + quarter * (rising ? 0.326 : 0.362)
            const cy1 = rising ? midY + sign * amp * 0.51208 : midY + sign * amp
            const cx2 = x0 + quarter * (rising ? 0.638 : 0.674)
            const cy2 = rising ? y1 : midY + sign * amp * 0.51208
            points.push(Qt.point(x1, y1))
            cmds.push("C" + cx1.toFixed(3) + "," + cy1.toFixed(3)
                + " " + cx2.toFixed(3) + "," + cy2.toFixed(3)
                + " " + x1.toFixed(3) + "," + y1.toFixed(3))
        }
        return ({points: points, svgPath: cmds.join(" ")})
    }
    readonly property var wavePoints: root.waveGeometry.points
    readonly property string waveSvgPath: root.waveGeometry.svgPath
    implicitWidth: Kirigami.Units.gridUnit * 6
    implicitHeight: Kirigami.Units.smallSpacing * 2
    Accessible.ignored: true

    Item {
        anchors.fill: parent
        transform: Scale { origin.x: root.width / 2; xScale: root.mirrored ? -1 : 1 }
        Rectangle {
            objectName: "topBarMediaInactiveTrack"
            x: root.inactiveOffset
            width: Math.max(0, parent.width - x)
            height: Kirigami.Units.smallSpacing / 2
            anchors.verticalCenter: parent.verticalCenter
            radius: height / 2
            color: root.inactiveColor
        }
        Item {
            objectName: "topBarMediaActiveClip"
            width: root.activeExtent
            height: parent.height
            clip: true
            Rectangle {
                width: parent.width
                height: Kirigami.Units.smallSpacing / 2
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: root.activeColor
                visible: !root.waveActive
            }
            Shape {
                id: wave
                objectName: "topBarMediaWave"
                width: root.width + root.wavelength * 2
                height: root.height
                visible: root.waveActive
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.activeColor
                    strokeWidth: Kirigami.Units.smallSpacing / 2
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    startX: 0
                    startY: root.height / 2
                    PathSvg {
                        id: wavePath
                        objectName: "topBarMediaWavePath"
                        path: root.waveSvgPath
                    }
                }
            }
            XAnimator {
                objectName: "topBarMediaWaveAnimation"
                target: wave
                from: -root.wavelength
                to: 0
                // Uniform travel joins periodic endpoints without a velocity jump.
                // The default linear curve is intentional for this continuous loop.
                duration: root.cycleDuration
                loops: Animation.Infinite
                running: root.waveActive
            }
        }
    }
}
