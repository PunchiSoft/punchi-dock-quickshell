// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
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

    readonly property real scale: root.hopMode ? 1.0
        : (root.motionEnabled ? root.motionScale : 1.0)

    // Hop profile of the header islands, matching the menu cells.
    readonly property bool hopMode: root.animationMode === "hop"
    readonly property real hopLift: Kirigami.Units.gridUnit * 0.3
    property real hopOffset: 0
    property real hopStretchX: 1
    property real hopStretchY: 1
    property bool hopTransitionActive: false

    // The phase durations come from the reference; the gravity fall needs them.
    readonly property SequentialAnimation hopImpulse: SequentialAnimation {
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "hopOffset"
                to: -root.hopLift
                duration: 110
                easing.type: PunchiMotion.referenceOutQuad
            }
            NumberAnimation {
                target: root
                property: "hopStretchX"
                to: 0.940
                duration: 110
                easing.type: PunchiMotion.referenceOutQuad
            }
            NumberAnimation {
                target: root
                property: "hopStretchY"
                to: 1.090
                duration: 110
                easing.type: PunchiMotion.referenceOutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "hopOffset"
                to: 0.0
                duration: 115
                easing.type: PunchiMotion.referenceInQuad
            }
            NumberAnimation {
                target: root
                property: "hopStretchX"
                to: 1.045
                duration: 115
                easing.type: PunchiMotion.referenceInQuad
            }
            NumberAnimation {
                target: root
                property: "hopStretchY"
                to: 0.960
                duration: 115
                easing.type: PunchiMotion.referenceInQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "hopStretchX"
                to: 1.0
                duration: 170
                easing.type: PunchiMotion.referenceOutCubic
            }
            NumberAnimation {
                target: root
                property: "hopStretchY"
                to: 1.0
                duration: 170
                easing.type: PunchiMotion.referenceOutCubic
            }
        }
        onRunningChanged: root.syncHopTransition()
    }
    readonly property ParallelAnimation hopSettle: ParallelAnimation {
        NumberAnimation {
            target: root
            property: "hopOffset"
            to: 0.0
            duration: 150
            easing.type: PunchiMotion.referenceOutCubic
        }
        NumberAnimation {
            target: root
            property: "hopStretchX"
            to: 1.0
            duration: 150
            easing.type: PunchiMotion.referenceOutCubic
        }
        NumberAnimation {
            target: root
            property: "hopStretchY"
            to: 1.0
            duration: 150
            easing.type: PunchiMotion.referenceOutCubic
        }
        onRunningChanged: root.syncHopTransition()
    }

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

    function syncHopTransition(): void {
        root.hopTransitionActive = hopImpulse.running || hopSettle.running
    }
    function resetHop(): void {
        hopImpulse.stop()
        hopSettle.stop()
        root.hopOffset = 0
        root.hopStretchX = 1
        root.hopStretchY = 1
        root.hopTransitionActive = false
    }
    function stopAnimations(): void {
        root.individualMotion.stop()
        root.settleMotion.stop()
        root.pulseMotion.stop()
        root.bounceMotion.stop()
    }
    function update(): void {
        root.stopAnimations()
        root.resetHop()
        if (!root.motionEnabled || root.animationMode === "none") {
            root.motionScale = 1.0
            return
        }
        if (root.hopMode) {
            root.motionScale = 1.0
            if (root.hovered) hopImpulse.restart()
            else hopSettle.restart()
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
