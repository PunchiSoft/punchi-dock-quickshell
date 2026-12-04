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
    property color activeColor: Kirigami.Theme.highlightColor
    property color inactiveColor: Qt.alpha(Kirigami.Theme.textColor, 0.22)
    readonly property real fraction: Number.isFinite(position) ? Math.max(0, Math.min(1, position)) : 0
    readonly property real wavelength: Kirigami.Units.gridUnit * 2
    readonly property int cycleDuration: Kirigami.Units.veryLongDuration * 3
    readonly property bool waveActive: visible && playing && !reducedMotion
        && cycleDuration > 0 && width > 0 && fraction > 0
    // Static geometry changes only on resize/theme metrics. Translation is LOW
    // cost: one render-thread animator, no path rebuild or provider read per frame.
    readonly property var wavePoints: {
        const extent = Math.max(0, width) + wavelength * 2
        const segments = Math.min(512, Math.max(24, Math.ceil(extent / wavelength * 24)))
        const points = []
        for (let index = 0; index <= segments; index++) {
            const x = extent * index / segments
            points.push(Qt.point(x, height / 2 + Math.sin(x / wavelength * Math.PI * 2) * height / 4))
        }
        return points
    }
    implicitWidth: Kirigami.Units.gridUnit * 6
    implicitHeight: Kirigami.Units.smallSpacing * 2
    Accessible.ignored: true

    Item {
        anchors.fill: parent
        transform: Scale { origin.x: root.width / 2; xScale: root.mirrored ? -1 : 1 }
        Rectangle {
            x: parent.width * root.fraction
            width: parent.width - x
            height: Kirigami.Units.smallSpacing / 2
            anchors.verticalCenter: parent.verticalCenter
            radius: height / 2
            color: root.inactiveColor
        }
        Item {
            width: parent.width * root.fraction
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
                width: root.width + root.wavelength * 2
                height: root.height
                visible: root.waveActive
                ShapePath {
                    strokeColor: root.activeColor
                    strokeWidth: Kirigami.Units.smallSpacing / 2
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    startX: 0
                    startY: root.height / 2
                    PathPolyline { path: root.wavePoints }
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
