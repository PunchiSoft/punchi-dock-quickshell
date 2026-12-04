// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion

// Hover, selection and press surface of one menu cell, ported from the original
// menu so the dock conversation keeps the same four hover modes. The frame and
// its content share one scale, and reduced motion always settles at 1.0.
Rectangle {
    id: root

    property bool hovered: false
    property bool selected: false
    property bool pressed: false
    property bool motionEnabled: true
    property string animationMode: "pulse"
    property real motionScale: 1.0

    readonly property real visualScale: root.motionEnabled ? root.motionScale : 1.0

    // Hop profile from the owner's technical reference: underdamped hover scale,
    // a three-phase vertical impulse with gravity acceleration, squash and stretch
    // pivoted at the icon base, and a clean OutCubic settle. It stays separate from
    // motionScale so the four legacy modes keep their exact behavior.
    readonly property bool hopMode: root.animationMode === "hop"
    // Reference calibration (a 40 px cell lifts 5.5 px); expressed in theme units.
    readonly property real hopLift: Kirigami.Units.gridUnit * 0.3
    property real hopOffset: 0
    property real hopStretchX: 1
    property real hopStretchY: 1
    property real hopHoverScale: root.hovered && root.motionEnabled ? 1.07 : 1.0
    property real hopPressScale: root.pressed && root.motionEnabled ? 0.91 : 1.0
    // Set from the animations, so the tile only keeps a GPU layer while the jump
    // actually runs instead of one permanent layer per visible tile.
    property bool hopTransitionActive: false

    readonly property real iconScaleX: root.hopMode
        ? root.hopHoverScale * root.hopPressScale * root.hopStretchX : 1.0
    readonly property real iconScaleY: root.hopMode
        ? root.hopHoverScale * root.hopPressScale * root.hopStretchY : 1.0
    readonly property real iconHopY: root.hopMode ? root.hopOffset : 0.0
    readonly property bool iconLayerActive: root.hopMode && root.motionEnabled
        && (root.hovered || root.pressed || root.hopTransitionActive)

    Behavior on hopHoverScale {
        enabled: root.motionEnabled
        NumberAnimation {
            duration: 175
            easing.type: PunchiMotion.referenceOutCubic
        }
    }
    Behavior on hopPressScale {
        enabled: root.motionEnabled
        NumberAnimation {
            duration: 95
            easing.type: PunchiMotion.referenceOutQuad
        }
    }

    // The phase durations come from the reference: the jump's rhythm depends on
    // their proportions, and the gravity fall must reach the floor without easing
    // out first.
    SequentialAnimation {
        id: hopImpulse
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
    ParallelAnimation {
        id: hopSettle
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
    function updateHoverAnimation(): void {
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

    color: root.selected || root.hovered
        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
        : "transparent"
    border.color: root.selected ? Kirigami.Theme.highlightColor : "transparent"
    border.width: root.selected ? 2 : 0
    radius: Kirigami.Units.cornerRadius * 2
    scale: root.motionEnabled && root.pressed
        && root.animationMode !== "none" && !root.hopMode ? 0.97 : root.visualScale
    antialiasing: true
    Accessible.ignored: true

    onHoveredChanged: root.updateHoverAnimation()
    onAnimationModeChanged: root.updateHoverAnimation()
    onMotionEnabledChanged: root.updateHoverAnimation()

    Behavior on color {
        enabled: root.motionEnabled
        // The theme owns the speed; the shared enter curve keeps the fade legible
        // without a fixed floor that would override the animation preference.
        ColorAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.ease
        }
    }
}
