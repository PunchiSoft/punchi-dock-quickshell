// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import "../../config/PunchiMotion.js" as PunchiMotion

// Pointer-hover motion of one compact-menu island. It ports the four hover modes
// of the application cells so the header answers a pointer with the same small
// motion configured in Settings → Menu → Hover animation, and never with a frame:
// the frame belongs to keyboard focus only.
QtObject {
    id: root

    property bool hovered: false
    property bool motionEnabled: true
    property string animationMode: "pulse"
    property real motionScale: 1.0

    readonly property real scale: root.motionEnabled ? root.motionScale : 1.0

    readonly property NumberAnimation individualMotion: NumberAnimation {
        target: root
        property: "motionScale"
        to: 1.03
        duration: 130
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.enter
    }
    readonly property NumberAnimation settleMotion: NumberAnimation {
        target: root
        property: "motionScale"
        to: 1.0
        duration: 100
        easing.type: Easing.BezierSpline
        easing.bezierCurve: PunchiMotion.enter
    }
    readonly property SequentialAnimation pulseMotion: SequentialAnimation {
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 1.03
            duration: 95
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.enter
        }
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 1.0
            duration: 125
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
    }
    readonly property SequentialAnimation bounceMotion: SequentialAnimation {
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 1.03
            duration: 80
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.enter
        }
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 0.985
            duration: 70
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 1.012
            duration: 65
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.enter
        }
        NumberAnimation {
            target: root
            property: "motionScale"
            to: 1.0
            duration: 80
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.enter
        }
    }

    function stopAnimations(): void {
        root.individualMotion.stop()
        root.settleMotion.stop()
        root.pulseMotion.stop()
        root.bounceMotion.stop()
    }
    function update(): void {
        root.stopAnimations()
        if (!root.motionEnabled || root.animationMode === "none") {
            root.motionScale = 1.0
            return
        }
        if (!root.hovered) {
            root.settleMotion.restart()
            return
        }
        if (root.animationMode === "individual") root.individualMotion.restart()
        else if (root.animationMode === "bounce") root.bounceMotion.restart()
        else root.pulseMotion.restart()
    }

    onHoveredChanged: root.update()
    onAnimationModeChanged: root.update()
    onMotionEnabledChanged: root.update()
}
