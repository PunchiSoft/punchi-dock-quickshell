// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Feature-local per-screen interaction state machine for the top-panel
// expandable icon group. Hover is the sole mouse trigger; keyboard and direct
// touch can reveal/dismiss without mouse hover. Never persists state.
QtObject {
    id: root

    property bool enabled: false
    property bool hasExpandableItems: false
    property bool chevronHovered: false
    property bool contentHovered: false
    property bool popupOpen: false
    property bool keyboardFocused: false
    property bool motionEnabled: true
    property real revealProgress: 0

    property int openDelayMs: 120
    property int closeDelayMs: 450

    property bool expanded: false
    property bool touchLatched: false
    property bool escapeSuppressed: false

    readonly property bool active: enabled && hasExpandableItems
    readonly property bool pointerInside: chevronHovered || contentHovered
    readonly property bool keepOpen: pointerInside || popupOpen || keyboardFocused || touchLatched

    readonly property string state: {
        if (!active)
            return "collapsed"
        if (expanded) {
            if (closeTimer.running)
                return "closingDelay"
            if (motionEnabled && revealProgress < 0.99)
                return "expanding"
            return "expanded"
        }
        if (openTimer.running)
            return "openingDelay"
        if (motionEnabled && revealProgress > 0.01)
            return "contracting"
        return "collapsed"
    }

    signal closePopupRequested()
    signal focusChevronRequested()

    readonly property Timer openTimer: Timer {
        interval: Math.max(0, root.openDelayMs)
        repeat: false
        onTriggered: {
            if (root.active && root.pointerInside && !root.escapeSuppressed)
                root.expanded = true
        }
    }

    readonly property Timer closeTimer: Timer {
        interval: Math.max(0, root.closeDelayMs)
        repeat: false
        onTriggered: {
            if (!root.keepOpen)
                root.expanded = false
        }
    }

    function reset(): void {
        openTimer.stop()
        closeTimer.stop()
        touchLatched = false
        escapeSuppressed = false
        expanded = false
    }

    function openByKeyboard(): void {
        if (!active)
            return
        openTimer.stop()
        closeTimer.stop()
        escapeSuppressed = false
        expanded = true
    }

    function openByTouch(): void {
        if (!active)
            return
        openTimer.stop()
        closeTimer.stop()
        escapeSuppressed = false
        touchLatched = true
        expanded = true
    }

    function dismissFromOutsideTouch(): void {
        if (!touchLatched && !expanded)
            return
        openTimer.stop()
        closeTimer.stop()
        touchLatched = false
        expanded = false
    }

    // Escape dismisses an associated popup first, then collapses the group and
    // returns focus to the chevron without immediately reopening under a
    // stationary pointer.
    function handleEscape(): bool {
        if (!active)
            return false
        if (popupOpen) {
            closePopupRequested()
            return true
        }
        if (expanded || openTimer.running) {
            openTimer.stop()
            closeTimer.stop()
            touchLatched = false
            escapeSuppressed = pointerInside
            expanded = false
            focusChevronRequested()
            return true
        }
        return false
    }

    function evaluate(): void {
        if (!active) {
            reset()
            return
        }
        const inside = chevronHovered || contentHovered
        const hold = inside || popupOpen || keyboardFocused || touchLatched
        if (!inside && escapeSuppressed)
            escapeSuppressed = false

        if (expanded) {
            openTimer.stop()
            if (hold) {
                closeTimer.stop()
            } else if (!closeTimer.running) {
                closeTimer.restart()
            }
            return
        }

        // Currently collapsed or contracting.
        closeTimer.stop()
        if (popupOpen || touchLatched) {
            openTimer.stop()
            expanded = true
            return
        }
        if (inside && !escapeSuppressed) {
            // Re-entering mid-contraction reverses immediately from the
            // displayed progress instead of stalling for openDelayMs.
            if (revealProgress > 0.01) {
                openTimer.stop()
                expanded = true
            } else if (!openTimer.running) {
                openTimer.restart()
            }
        } else {
            openTimer.stop()
        }
    }

    onActiveChanged: evaluate()
    onPointerInsideChanged: evaluate()
    onPopupOpenChanged: evaluate()
    onKeyboardFocusedChanged: evaluate()
    onTouchLatchedChanged: evaluate()
    onExpandedChanged: evaluate()
}
