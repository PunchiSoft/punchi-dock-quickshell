// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiTrayAutoHidePolicy.js" as Policy

// Horizontal chevron and clipped reveal container for automatic top-panel
// icons. Opens to the left of the chevron with one of the 5 configured motion
// styles, reusing PunchiMotion.js curves and respecting reduced motion.
// Mouse interaction on the chevron is strictly hover-only (no click latch).
Item {
    id: root
    objectName: "topBarTrayRevealGroup"

    property bool autoHideEnabled: false
    property bool hasExpandableItems: false
    property bool canReveal: true
    property string animationMode: "elastic"
    property bool reducedMotion: false
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property real maxClipWidth: 10000
    property bool popupOpen: false
    property bool selectionActive: false
    property var pointerOverFn: null
    property real tooltipAnchorFloorY: 0

    readonly property string effectiveAnimationMode: Policy.normalizeRevealAnimation(root.animationMode)
    readonly property bool animate: !root.reducedMotion
        && root.effectiveAnimationMode !== "none"
        && Kirigami.Units.longDuration > 0
    // Multiplicative KDE animation speed factor (1.0 at Kirigami's default 200 ms).
    readonly property real durationScale: Kirigami.Units.longDuration > 0
        ? Kirigami.Units.longDuration / 200.0 : 0

    readonly property alias controller: revealController
    readonly property alias chevronButton: chevron
    readonly property alias revealedContainer: innerSlot
    default property alias contentData: innerSlot.data

    readonly property bool active: root.autoHideEnabled && root.hasExpandableItems && root.canReveal
    readonly property bool expanded: revealController.expanded
    readonly property string revealState: revealController.state
    readonly property real contentWidth: innerSlot.implicitWidth
    readonly property real chevronWidth: chevron.implicitWidth
    readonly property real gapWidth: Kirigami.Units.smallSpacing

    // Unified reveal progress [0..1] (may briefly overshoot > 1 during elastic
    // opening while clipWidth stays capped at maxClipWidth).
    property real revealProgress: 0
    // Keep the first-to-last delay bounded even on a wide monitor. The
    // monotonic sweep prevents the elastic rebound from replaying the reveal.
    property int itemCount: 0
    property real sweepProgress: 0
    readonly property int itemDuration: 100
    readonly property int sweepDelay: Math.min(240, Math.max(0, itemCount - 1) * 55)
    readonly property int sweepDuration: itemDuration + sweepDelay
    // A separate instant state also cancels an in-flight transition when
    // reduced motion is enabled or the user chooses no animation.
    state: !root.animate ? "instant" : (root.expanded ? "revealed" : "collapsed")
    states: [
        State {
            name: "instant"
            PropertyChanges {
                root.revealProgress: root.expanded ? 1.0 : 0.0
                root.sweepProgress: root.expanded ? 1.0 : 0.0
            }
        },
        State { name: "collapsed" },
        State {
            name: "revealed"
            PropertyChanges {
                root.revealProgress: 1.0
                root.sweepProgress: 1.0
            }
        }
    ]
    // Select direction before Qt starts the transition. Each animation
    // retargets from the current progress, including rapid hover reversals.
    transitions: [
        Transition {
            from: "collapsed"
            to: "revealed"
            enabled: root.effectiveAnimationMode === "elastic"
            NumberAnimation {
                target: root
                property: "sweepProgress"
                duration: Math.round(root.sweepDuration * root.durationScale)
            }
            NumberAnimation {
                target: root
                property: "revealProgress"
                // Match the compact PunchiMenuHeader search island.
                duration: Math.round(680 * root.durationScale)
                easing.type: PunchiMotion.referenceOutElastic
                easing.amplitude: PunchiMotion.expansionElasticAmplitude
                easing.period: PunchiMotion.expansionElasticPeriod
            }
        },
        Transition {
            from: "revealed"
            to: "collapsed"
            enabled: root.effectiveAnimationMode === "elastic"
            NumberAnimation {
                target: root
                property: "sweepProgress"
                duration: Math.round(240 * root.durationScale)
            }
            NumberAnimation {
                target: root
                property: "revealProgress"
                duration: Math.round(240 * root.durationScale)
                easing.type: PunchiMotion.referenceOutCubic
            }
        },
        Transition {
            from: "collapsed"
            to: "revealed"
            enabled: root.effectiveAnimationMode !== "elastic"
            NumberAnimation {
                target: root
                property: "revealProgress"
                duration: Math.round((root.effectiveAnimationMode === "fade" ? 200 : 280) * root.durationScale)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.enter
            }
        },
        Transition {
            from: "revealed"
            to: "collapsed"
            enabled: root.effectiveAnimationMode !== "elastic"
            NumberAnimation {
                target: root
                property: "revealProgress"
                duration: Math.round(200 * root.durationScale)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.exit
            }
        }
    ]

    readonly property real targetContentWidth: Math.min(root.maxClipWidth, root.contentWidth)
    readonly property real clipWidth: {
        if (!root.active)
            return root.hasExpandableItems ? root.contentWidth : 0
        if (root.effectiveAnimationMode === "fade")
            return root.revealProgress > 0.001 ? root.targetContentWidth : 0
        return Math.max(0, Math.min(root.maxClipWidth, root.contentWidth * root.revealProgress))
    }
    readonly property real contentOpacity: {
        if (!root.active)
            return 1.0
        if (root.effectiveAnimationMode === "fade" || root.effectiveAnimationMode === "slide-fade")
            return Math.max(0, Math.min(1, root.revealProgress))
        return root.revealProgress > 0.01 ? 1.0 : 0.0
    }

    signal closePopupRequested()

    visible: root.hasExpandableItems
    implicitWidth: root.active
        ? root.clipWidth + (root.clipWidth > 0 ? root.gapWidth : 0) + chevron.implicitWidth
        : root.contentWidth
    implicitHeight: Math.max(chevron.implicitHeight, innerSlot.implicitHeight)
    Layout.alignment: Qt.AlignVCenter

    PunchiTrayRevealController {
        id: revealController
        enabled: root.autoHideEnabled && root.canReveal
        hasExpandableItems: root.hasExpandableItems
        chevronHovered: chevronHover.hovered
        contentHovered: root.active && (groupHover.hovered || clipHover.hovered)
        popupOpen: root.popupOpen
        keyboardFocused: chevron.activeFocus || innerSlot.activeFocus
        motionEnabled: root.animate
        revealProgress: root.revealProgress
        onClosePopupRequested: root.closePopupRequested()
        onFocusChevronRequested: {
            if (chevron.visible && chevron.enabled)
                chevron.forceActiveFocus(Qt.OtherFocusReason)
        }
    }

    // Continuous non-blocking hover bridge across revealed items, gap, and chevron.
    HoverHandler {
        id: groupHover
        enabled: root.active && (revealController.expanded || root.revealProgress > 0.01)
        blocking: false
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    Item {
        id: revealClip
        objectName: "topBarTrayRevealClip"
        x: root.active ? chevron.x - root.gapWidth - width : 0
        y: Math.round((root.height - height) / 2)
        width: root.clipWidth
        height: root.implicitHeight
        clip: root.active
        // Let the nested layout measure its children on the first reveal.
        visible: root.expanded || width > 0

        HoverHandler {
            id: clipHover
            enabled: root.active && revealClip.visible
            blocking: false
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }

        FocusScope {
            id: innerSlot
            objectName: "topBarTrayRevealContent"
            // Fixed width inside the clipped viewport so delegates never reflow
            // or churn layouts during the opening/closing animation.
            // The viewport grows to the left. Keep the row on its moving
            // edge so the icons follow the overshoot instead of cancelling it.
            x: root.active && (root.effectiveAnimationMode === "slide"
                || root.effectiveAnimationMode === "slide-fade")
                ? Math.round(revealClip.width - width) : 0
            y: Math.round((revealClip.height - height) / 2)
            width: implicitWidth
            height: implicitHeight
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            opacity: root.contentOpacity
            enabled: !root.active || root.revealProgress > 0.25

            Keys.onEscapePressed: event => {
                if (revealController.handleEscape())
                    event.accepted = true
            }
        }
    }

    AbstractButton {
        id: chevron
        objectName: "topBarTrayRevealChevron"
        visible: root.active
        // Follow the width already assigned by RowLayout, even mid-frame.
        x: root.width - width
        y: Math.round((root.height - height) / 2)
        focusPolicy: Qt.StrongFocus
        hoverEnabled: false
        padding: Kirigami.Units.smallSpacing
        leftPadding: Kirigami.Units.smallSpacing
        rightPadding: Kirigami.Units.smallSpacing
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        implicitWidth: Math.max(Math.round(root.iconSize * 0.85) + leftPadding + rightPadding,
            Kirigami.Units.gridUnit * 1.35)
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.75,
            root.iconSize + topPadding + bottomPadding)

        readonly property bool pointerHovered: root.pointerOverFn
            ? root.pointerOverFn(chevron) : chevronHover.hovered
        readonly property bool hoverEmphasis: chevron.pointerHovered && !root.selectionActive
        readonly property bool focusVisible: chevron.activeFocus && chevron.Window.active

        Accessible.name: revealController.expanded
            ? qsTr("Collapse hidden panel icons")
            : qsTr("Show hidden panel icons")
        Accessible.role: Accessible.Button
        Accessible.checked: revealController.expanded
        Accessible.onPressAction: revealController.openByKeyboard()

        readonly property string chevronTooltipText: {
            if (!revealController.expanded)
                return qsTr("Show more icons.")
            if (chevron.pointerHovered)
                return qsTr("Move the pointer away from the tray to hide these icons.")
            return qsTr("Press Escape to hide these icons.")
        }

        PunchiBalloonTooltip {
            objectName: "topBarTrayRevealChevronTooltip"
            targetItem: chevron
            preferredEdge: "bottom"
            anchorBottomFloorY: root.tooltipAnchorFloorY
            text: chevron.chevronTooltipText
            visible: chevron.visible && !root.selectionActive
                && (chevron.hoverEmphasis || chevron.focusVisible)
        }

        // Mouse hover ONLY — never click-to-pin, latch, or toggle on mouse.
        HoverHandler {
            id: chevronHover
            enabled: chevron.visible
            blocking: false
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }

        // Direct touch ONLY — ignores mouse so mouse clicks remain strictly no-op.
        TapHandler {
            id: chevronTouchTap
            enabled: chevron.visible
            acceptedDevices: PointerDevice.TouchScreen
            acceptedButtons: Qt.LeftButton
            onTapped: revealController.openByTouch()
        }

        // Absorb mouse clicks without mutating controller state or clicking through.
        MouseArea {
            id: mouseClickGuard
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: false
            onPressed: mouse => { mouse.accepted = true }
            onReleased: mouse => { mouse.accepted = true }
            onClicked: mouse => { mouse.accepted = true }
        }

        Keys.onSpacePressed: event => {
            revealController.openByKeyboard()
            event.accepted = true
        }
        Keys.onReturnPressed: event => {
            revealController.openByKeyboard()
            event.accepted = true
        }
        Keys.onEnterPressed: event => {
            revealController.openByKeyboard()
            event.accepted = true
        }
        Keys.onEscapePressed: event => {
            if (revealController.handleEscape())
                event.accepted = true
        }

        contentItem: Item {
            implicitWidth: Math.max(12, Math.round(root.iconSize * 0.72))
            implicitHeight: root.iconSize

            Kirigami.Icon {
                id: chevronIcon
                objectName: "topBarTrayRevealChevronIcon"
                anchors.centerIn: parent
                width: Math.max(12, Math.round(root.iconSize * 0.72))
                height: width
                source: "go-previous-symbolic"
                fallback: "arrow-left-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
                rotation: Math.max(0, Math.min(180, 180 * root.revealProgress))
                Accessible.ignored: true
            }
        }

        background: Rectangle {
            radius: Kirigami.Units.cornerRadius * 2
            color: revealController.expanded ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                : chevron.hoverEmphasis ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                : "transparent"
            border.width: chevron.focusVisible
                ? Math.max(1, Kirigami.Units.smallSpacing / 4) : 0
            border.color: Kirigami.Theme.highlightColor

            Behavior on color {
                enabled: root.animate
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }
    }
}
