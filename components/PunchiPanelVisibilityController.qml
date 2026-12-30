// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import QtQuick
import "../config/PunchiMotion.js" as PunchiMotion

QtObject {
    id: root
    property bool autoHide: false
    property bool dodgeWindows: false
    property bool overlapAvailable: false
    property bool overlapping: false
    property bool showingDesktop: false
    readonly property bool edgeMode: autoHide || dodgeWindows
    readonly property bool shouldHide: autoHide
        || (dodgeWindows && overlapAvailable && overlapping && !showingDesktop)
    property bool pointerInside: false
    property bool menuOpen: false
    // A window preview keeps the dock revealed while the pointer moves from the
    // icon into the expanded frame.
    property bool previewOpen: false
    property bool keyboardFocused: false
    property bool configuring: false
    // Verified critical desktop activity (such as an active screen recording,
    // screen-cast, camera capture, or printer error) keeps an auto-hidden
    // panel revealed without fabricating a popup until the last reason clears.
    property bool criticalHold: false
    property bool reducedMotion: false
    property int transitionDuration: 100
    property int hideDelay: 500
    // Entry-only settle for surfaces that want a small arrival bounce. The base
    // controller keeps it off so consumers such as the top bar keep the plain
    // drawer. The amplitude is Qt's OutBack overshoot: 1.2 peaks near 5% of the
    // travel.
    property bool entrySettle: false
    property real entrySettleOvershoot: 1.0
    property real entryDurationScale: 1.0
    property real exitDurationScale: 1.0
    signal hiding()
    signal revealing()
    readonly property bool interacting: pointerInside || menuOpen || previewOpen
        || keyboardFocused || configuring || criticalHold
    property bool revealed: true
    property bool surfaceVisible: true
    // Set before revealed changes so the slide behavior picks the entry curve
    // from a settled flag instead of racing the target update.
    property bool closing: false
    property real slideProgress: revealed || !edgeMode ? 1 : 0
    readonly property real boundedSlideProgress: Math.max(0, Math.min(1, slideProgress))
    readonly property real opacity: !edgeMode || boundedSlideProgress > 0 ? 1 : 0
    readonly property int effectiveDuration: reducedMotion ? 0 : Math.max(0, transitionDuration)

    Behavior on slideProgress {
        enabled: root.edgeMode && root.effectiveDuration > 0
        NumberAnimation {
            id: slide
            duration: Math.round(root.effectiveDuration * Math.max(0, root.closing ? root.exitDurationScale : root.entryDurationScale))
            // The drawer curve leaves at once and lands softly. The former
            // InCubic close spent the first part of the slide nearly stationary
            // and then snapped. Only an opted-in entry may pass the resting
            // position and settle back.
            easing.type: root.entrySettle && !root.closing ? PunchiMotion.referenceOutBack
                : Easing.BezierSpline
            easing.overshoot: root.entrySettleOvershoot
            easing.bezierCurve: PunchiMotion.drawer
            onRunningChanged: if (!running) Qt.callLater(root.settle)
        }
    }
    readonly property Timer hideTimer: Timer {
        interval: root.hideDelay
        onTriggered: root.hide()
    }
    function settle(): void {
        // The final state belongs to the current target, including instant mode
        // and interrupted closes. Never collapse while any content is moving.
        if (edgeMode && shouldHide && !revealed && boundedSlideProgress === 0)
            surfaceVisible = false
    }
    onSlideProgressChanged: if (boundedSlideProgress === 0) Qt.callLater(root.settle)
    function reveal(): void {
        hideTimer.stop()
        closing = false
        if (!revealed) revealing()
        surfaceVisible = true
        revealed = true
        if (shouldHide && !interacting) hideTimer.restart()
    }
    function hide(): void {
        if (!shouldHide || interacting) return
        if (!revealed) return
        closing = true
        hiding()
        revealed = false
        Qt.callLater(root.settle)
    }
    function evaluatePolicy(): void {
        if (dodgeWindows && !autoHide && shouldHide && !interacting) {
            // KDE has already settled the window geometry; react to overlap now.
            // The leave grace below belongs to pointer/menu interaction instead.
            hideTimer.stop()
            hide()
        } else reveal()
    }
    onAutoHideChanged: evaluatePolicy()
    onDodgeWindowsChanged: evaluatePolicy()
    onShouldHideChanged: evaluatePolicy()
    onInteractingChanged: {
        if (interacting) reveal()
        else if (shouldHide) hideTimer.restart()
    }
    onEffectiveDurationChanged: {
        if (effectiveDuration === 0) slide.complete()
        Qt.callLater(root.settle)
    }
    Component.onCompleted: {
        evaluatePolicy()
    }
}
