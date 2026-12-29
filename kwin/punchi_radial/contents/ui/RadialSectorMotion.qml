// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import "RadialMotion.js" as RadialMotion

// Per-sector selection motion controller supporting all five menu-parity modes:
// none, individual, pulse, bounce, and radialHop (default).
// Radial hop translates along the outward unit vector (ux, uy) while keeping
// glyphs upright and hit bounds completely static.
QtObject {
    id: root

    property bool selected: false
    property bool motionEnabled: true
    property string animationMode: "radialHop"
    property real hopDistance: Kirigami.Units.gridUnit * RadialMotion.HOP_LIFT_GRID_UNITS
    property real ux: 0.0
    property real uy: -1.0

    property real radialOffset: 0.0
    property real stretchX: 1.0
    property real stretchY: 1.0
    property real itemScale: 1.0

    readonly property real translateX: root.ux * root.radialOffset
    readonly property real translateY: root.uy * root.radialOffset

    function dur(ms: int): int {
        return RadialMotion.scaledDuration(ms, Kirigami.Units.shortDuration, root.motionEnabled)
    }

    function stopAllAndSnap(): void {
        hopImpulse.stop()
        hopSettle.stop()
        scalePulse.stop()
        scaleBounce.stop()
        scaleSettle.stop()
        radialOffset = 0.0
        stretchX = 1.0
        stretchY = 1.0
        itemScale = (root.selected && root.animationMode === "individual") ? 1.12 : 1.0
    }

    function triggerSelection(): void {
        hopImpulse.stop()
        hopSettle.stop()
        scalePulse.stop()
        scaleBounce.stop()
        scaleSettle.stop()

        if (!root.motionEnabled || root.animationMode === "none") {
            radialOffset = 0.0
            stretchX = 1.0
            stretchY = 1.0
            itemScale = 1.0
            return
        }

        if (root.selected) {
            if (root.animationMode === "radialHop") {
                itemScale = 1.0
                hopImpulse.restart()
            } else if (root.animationMode === "individual") {
                radialOffset = 0.0
                stretchX = 1.0
                stretchY = 1.0
                scaleSettle.to = 1.12
                scaleSettle.restart()
            } else if (root.animationMode === "pulse") {
                radialOffset = 0.0
                stretchX = 1.0
                stretchY = 1.0
                scalePulse.restart()
            } else if (root.animationMode === "bounce") {
                radialOffset = 0.0
                stretchX = 1.0
                stretchY = 1.0
                scaleBounce.restart()
            }
        } else {
            if (root.animationMode === "radialHop") {
                hopSettle.restart()
            } else {
                radialOffset = 0.0
                stretchX = 1.0
                stretchY = 1.0
                scaleSettle.to = 1.0
                scaleSettle.restart()
            }
        }
    }

    onSelectedChanged: triggerSelection()
    onMotionEnabledChanged: if (!motionEnabled) stopAllAndSnap()
    onAnimationModeChanged: stopAllAndSnap()

    readonly property SequentialAnimation hopImpulse: SequentialAnimation {
        ParallelAnimation {
            NumberAnimation {
                target: root; property: "radialOffset"
                to: root.hopDistance
                duration: root.dur(RadialMotion.HOP_OUTWARD_MS)
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root; property: "stretchX"
                to: RadialMotion.HOP_STRETCH_OUT_X
                duration: root.dur(RadialMotion.HOP_OUTWARD_MS)
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root; property: "stretchY"
                to: RadialMotion.HOP_STRETCH_OUT_Y
                duration: root.dur(RadialMotion.HOP_OUTWARD_MS)
                easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root; property: "radialOffset"
                to: 0.0
                duration: root.dur(RadialMotion.HOP_RETURN_MS)
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: root; property: "stretchX"
                to: RadialMotion.HOP_STRETCH_IN_X
                duration: root.dur(RadialMotion.HOP_RETURN_MS)
                easing.type: Easing.InQuad
            }
            NumberAnimation {
                target: root; property: "stretchY"
                to: RadialMotion.HOP_STRETCH_IN_Y
                duration: root.dur(RadialMotion.HOP_RETURN_MS)
                easing.type: Easing.InQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root; property: "stretchX"
                to: 1.0
                duration: root.dur(RadialMotion.HOP_SETTLE_MS)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root; property: "stretchY"
                to: 1.0
                duration: root.dur(RadialMotion.HOP_SETTLE_MS)
                easing.type: Easing.OutCubic
            }
        }
    }

    readonly property ParallelAnimation hopSettle: ParallelAnimation {
        NumberAnimation {
            target: root; property: "radialOffset"
            to: 0.0
            duration: root.dur(RadialMotion.HOP_RESET_MS)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root; property: "stretchX"
            to: 1.0
            duration: root.dur(RadialMotion.HOP_RESET_MS)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root; property: "stretchY"
            to: 1.0
            duration: root.dur(RadialMotion.HOP_RESET_MS)
            easing.type: Easing.OutCubic
        }
    }

    readonly property NumberAnimation scaleSettle: NumberAnimation {
        target: root; property: "itemScale"
        to: 1.0
        duration: root.dur(RadialMotion.SECTOR_TRANSITION_MS)
        easing.type: Easing.OutCubic
    }

    readonly property SequentialAnimation scalePulse: SequentialAnimation {
        NumberAnimation {
            target: root; property: "itemScale"
            to: 1.14
            duration: root.dur(95)
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root; property: "itemScale"
            to: 1.04
            duration: root.dur(125)
            easing.type: Easing.OutCubic
        }
    }

    readonly property SequentialAnimation scaleBounce: SequentialAnimation {
        NumberAnimation {
            target: root; property: "itemScale"
            to: 1.18
            duration: root.dur(95)
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root; property: "itemScale"
            to: 0.96
            duration: root.dur(85)
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root; property: "itemScale"
            to: 1.04
            duration: root.dur(110)
            easing.type: Easing.OutCubic
        }
    }
}
