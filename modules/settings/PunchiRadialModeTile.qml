// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// One exclusive window-switcher choice. Hover and keyboard focus replay two
// navigation steps; they never write the draft. Cost is low: one transform on a
// small diagram, only while the pointer or keyboard is on this tile, and the
// page unloads the group when the switcher is not being configured.
AbstractButton {
    id: tile
    property bool orbit: false
    property bool selected: false
    property int capacity: 8
    property string sizeMode: "normal"
    property string hoverAnimation: "radialHop"
    property bool showTitle: true
    property bool showDots: true
    property bool motionEnabled: true
    property string helpText: ""
    property int step: 0
    property real effectScale: 1
    property real effectOffset: 0

    readonly property int safeCount: capacity === 6 || capacity === 10 ? capacity : 8
    readonly property int markedSlot: {
        const base = tile.orbit ? 0 : Math.round(tile.safeCount / 4)
        return (base + tile.step) % tile.safeCount
    }
    readonly property int diagram: sizeMode === "small"
        ? Math.round(Kirigami.Units.gridUnit * 5.4)
        : (sizeMode === "large"
            ? Math.round(Kirigami.Units.gridUnit * 7.2)
            : Math.round(Kirigami.Units.gridUnit * 6.2))
    // Theme duration, scaled. Zero when motion is off or the theme duration is
    // zero, so reduced motion settles on the same frame instead of a fixed floor.
    readonly property bool animate: motionEnabled && Kirigami.Units.shortDuration > 0
    readonly property int turnDuration: animate ? Kirigami.Units.longDuration : 0
    readonly property int effectDuration: animate ? Kirigami.Units.longDuration : 0
    readonly property int stepPause: animate ? Kirigami.Units.longDuration * 2 : 0
    readonly property real hopDistance: Math.max(3, diagram * 0.045)
    readonly property string subtitle: orbit ? qsTr("Rotating ring") : qsTr("Fixed ring")
    readonly property var sampleIcons: [
        "system-file-manager", "utilities-terminal", "accessories-text-editor",
        "internet-web-browser", "multimedia-volume-control", "preferences-system",
        "accessories-calculator", "graphics-viewer", "office-calendar", "mail-client"
    ]
    readonly property var sampleFallbacks: [
        "folder", "utilities-terminal", "text-x-generic", "applications-internet",
        "audio-volume-high", "preferences-desktop", "accessories-calculator",
        "image-x-generic", "x-office-calendar", "mail-message"
    ]
    readonly property var sampleNames: [
        "Dolphin", "Konsole", "Kate", "Firefox", "Audio",
        "Plasma", "KCalc", "Gwenview", "Kalendar", "KMail"
    ]

    text: orbit ? "Punchi Orbit" : "Punchi Radial"
    Accessible.name: text + ". " + subtitle
    Accessible.description: helpText
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.checked: selected
    implicitWidth: Kirigami.Units.gridUnit * 10
    implicitHeight: diagram + Kirigami.Units.gridUnit * 4.2
    padding: Kirigami.Units.smallSpacing
    HoverHandler { cursorShape: Qt.PointingHandCursor }

    function play(): void {
        demo.stop()
        step = 0
        if (animate && enabled && visible)
            demo.start()
    }
    function reset(): void {
        demo.stop()
        hopAnim.stop()
        pulseAnim.stop()
        bounceAnim.stop()
        step = 0
        effectScale = 1
        effectOffset = 0
    }
    function playEffect(): void {
        if (!animate || hoverAnimation === "none" || hoverAnimation === "individual")
            return
        if (hoverAnimation === "radialHop")
            hopAnim.restart()
        else if (hoverAnimation === "pulse")
            pulseAnim.restart()
        else if (hoverAnimation === "bounce")
            bounceAnim.restart()
    }

    onCapacityChanged: reset()
    onMotionEnabledChanged: if (!motionEnabled) reset()
    onEnabledChanged: if (!enabled) reset()
    onVisibleChanged: if (!visible) reset()
    onStepChanged: if (step > 0) playEffect()
    onHoveredChanged: hovered ? play() : (visualFocus ? undefined : reset())
    onVisualFocusChanged: visualFocus ? play() : (hovered ? undefined : reset())

    SequentialAnimation {
        id: demo
        PauseAnimation { duration: tile.stepPause }
        PropertyAction { target: tile; property: "step"; value: 1 }
        PauseAnimation { duration: tile.stepPause }
        PropertyAction { target: tile; property: "step"; value: 2 }
        PauseAnimation { duration: tile.stepPause }
        PropertyAction { target: tile; property: "step"; value: 0 }
    }
    SequentialAnimation {
        id: hopAnim
        NumberAnimation {
            target: tile
            property: "effectOffset"
            to: tile.hopDistance
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
        NumberAnimation {
            target: tile
            property: "effectOffset"
            to: 0
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
    }
    SequentialAnimation {
        id: pulseAnim
        NumberAnimation {
            target: tile
            property: "effectScale"
            to: 1.16
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
        NumberAnimation {
            target: tile
            property: "effectScale"
            to: 1
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
    }
    SequentialAnimation {
        id: bounceAnim
        NumberAnimation {
            target: tile
            property: "effectScale"
            to: 0.92
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
        NumberAnimation {
            target: tile
            property: "effectScale"
            to: 1.14
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
        NumberAnimation {
            target: tile
            property: "effectScale"
            to: 1
            duration: tile.effectDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
    }

    PunchiBalloonTooltip {
        targetItem: tile
        preferredEdge: "top"
        text: tile.helpText
        visible: tile.helpText.length > 0 && (tile.hovered || tile.visualFocus)
    }

    background: Rectangle {
        radius: Kirigami.Units.cornerRadius
        color: Kirigami.Theme.backgroundColor
        border.width: tile.selected ? 2 : 1
        border.color: tile.selected
            ? Kirigami.Theme.highlightColor
            : Qt.alpha(Kirigami.Theme.textColor, tile.hovered ? 0.38 : 0.2)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.alpha(Kirigami.Theme.highlightColor,
                tile.down ? 0.16 : tile.selected ? 0.09 : tile.hovered ? 0.04 : 0)
            Accessible.ignored: true
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Kirigami.Units.smallSpacing
            color: "transparent"
            border.width: 1
            border.color: Kirigami.Theme.highlightColor
            visible: tile.visualFocus
            Accessible.ignored: true
        }
    }

    contentItem: Item {
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Kirigami.Units.smallSpacing
            width: Kirigami.Units.gridUnit
            height: width
            radius: width / 2
            color: tile.selected ? Kirigami.Theme.highlightColor : "transparent"
            border.color: tile.selected
                ? Kirigami.Theme.highlightColor
                : Qt.alpha(Kirigami.Theme.textColor, 0.38)
            Accessible.ignored: true
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.small
                height: width
                source: "dialog-ok"
                fallback: "checkmark"
                isMask: true
                color: Kirigami.Theme.highlightedTextColor
                visible: tile.selected
                Accessible.ignored: true
            }
        }
        Item {
            id: disc
            anchors.horizontalCenter: parent.horizontalCenter
            y: Kirigami.Units.smallSpacing
            width: tile.diagram
            height: width
            property real turn: tile.orbit ? -360 * tile.step / tile.safeCount : 0
            Behavior on turn {
                enabled: tile.animate
                NumberAnimation {
                    duration: tile.turnDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: PunchiMotion.move
                }
            }
            Item {
                id: shapeRing
                anchors.fill: parent
                rotation: disc.turn
                Repeater {
                    model: tile.safeCount
                    delegate: Shape {
                        id: sectorShape
                        required property int index
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        Accessible.ignored: true
                        ShapePath {
                            strokeWidth: 1
                            strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                            fillColor: !tile.orbit && sectorShape.index === tile.markedSlot
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.32)
                                : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                            PathSvg { path: tile.sectorPath(sectorShape.index) }
                        }
                    }
                }
            }
            Shape {
                anchors.fill: parent
                visible: tile.orbit
                preferredRendererType: Shape.CurveRenderer
                Accessible.ignored: true
                ShapePath {
                    strokeWidth: 1.5
                    strokeColor: Kirigami.Theme.highlightColor
                    fillColor: Qt.alpha(Kirigami.Theme.highlightColor, 0.29)
                    PathSvg { path: tile.sectorPath(0) }
                }
            }
            Item {
                anchors.fill: parent
                rotation: disc.turn
                Repeater {
                    model: tile.safeCount
                    delegate: Kirigami.Icon {
                        id: glyph
                        required property int index
                        readonly property real angle: -Math.PI / 2 + index * 2 * Math.PI / tile.safeCount
                        readonly property bool marked: index === tile.markedSlot
                        readonly property real ux: Math.cos(angle)
                        readonly property real uy: Math.sin(angle)
                        readonly property real shownScale: {
                            if (!marked)
                                return 1
                            if (tile.hoverAnimation === "individual")
                                return 1.12
                            if (tile.hoverAnimation === "pulse" || tile.hoverAnimation === "bounce")
                                return tile.animate ? tile.effectScale : 1.08
                            return 1
                        }
                        readonly property real shownOffset: {
                            if (!marked || tile.hoverAnimation !== "radialHop")
                                return 0
                            return tile.animate ? tile.effectOffset : tile.hopDistance
                        }
                        objectName: "radialSampleIcon" + index
                        width: Math.max(12, Math.round(disc.width * 0.16))
                        height: width
                        x: disc.width / 2 + ux * disc.width * 0.36 - width / 2
                        y: disc.height / 2 + uy * disc.height * 0.36 - height / 2
                        rotation: -disc.turn
                        source: tile.sampleIcons[index] || ""
                        fallback: tile.sampleFallbacks[index] || "application-x-executable"
                        isMask: false
                        scale: shownScale
                        Accessible.ignored: true
                        transform: Translate {
                            x: glyph.ux * glyph.shownOffset
                            y: glyph.uy * glyph.shownOffset
                        }
                        Label {
                            anchors.centerIn: parent
                            visible: !glyph.valid
                            text: String(glyph.index + 1)
                            font.bold: true
                            color: Kirigami.Theme.textColor
                            Accessible.ignored: true
                        }
                    }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 2
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.orbit ? "↶" : "•"
                    color: Kirigami.Theme.highlightColor
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize + 4
                    Accessible.ignored: true
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: tile.showTitle
                    text: tile.sampleNames[tile.markedSlot] || ""
                    font.pixelSize: Math.max(9, Kirigami.Theme.smallFont.pixelSize)
                    font.bold: true
                    color: Kirigami.Theme.textColor
                    Accessible.ignored: true
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 3
                    visible: tile.showDots
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: 4
                            height: 4
                            radius: 2
                            color: index === 0
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.24)
                            Accessible.ignored: true
                        }
                    }
                }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: subtitleLabel.top
            width: parent.width - Kirigami.Units.largeSpacing
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.text
            font.bold: true
            color: Kirigami.Theme.textColor
            Accessible.ignored: true
        }
        Label {
            id: subtitleLabel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Kirigami.Units.smallSpacing
            width: parent.width - Kirigami.Units.largeSpacing
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.subtitle
            font: Kirigami.Theme.smallFont
            color: Qt.alpha(Kirigami.Theme.textColor, 0.75)
            Accessible.ignored: true
        }
    }

    function sectorPath(slot: int): string {
        const count = Math.max(1, safeCount)
        const cx = diagram / 2
        const cy = cx
        const outer = Math.max(1, cx - 1)
        const inner = cx * 0.52
        const step = 2 * Math.PI / count
        const mid = -Math.PI / 2 + slot * step
        const gap = count >= 8 ? 0.014 : 0.018
        const a0 = mid - step / 2 + gap
        const a1 = mid + step / 2 - gap
        function pt(radius, angle) {
            return Number(cx + radius * Math.cos(angle)).toFixed(2) + " "
                + Number(cy + radius * Math.sin(angle)).toFixed(2)
        }
        const large = (a1 - a0) > Math.PI ? 1 : 0
        return "M " + pt(outer, a0)
            + " A " + outer.toFixed(2) + " " + outer.toFixed(2) + " 0 " + large + " 1 " + pt(outer, a1)
            + " L " + pt(inner, a1)
            + " A " + inner.toFixed(2) + " " + inner.toFixed(2) + " 0 " + large + " 0 " + pt(inner, a0)
            + " Z"
    }
}
