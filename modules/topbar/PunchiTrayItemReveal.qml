// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// The two strips share a single timeline. Visual distance accounts for gaps,
// hidden delegates and variable-width keyboard badges without per-item timers.
Translate {
    id: root
    required property Item button
    property PunchiTopBarTrayRevealGroup group: null
    readonly property bool sweeping: !!group && group.animate
        && group.effectiveAnimationMode === "elastic" && group.itemCount > 1
        && group.sweepProgress < 1
    readonly property real offset: sweeping && button.parent ? button.parent.x + button.x : 0
    readonly property real position: sweeping
        ? Math.min(1, Math.max(0, offset / Math.max(1, group.contentWidth - button.width))) : 0
    readonly property real phase: sweeping
        ? Math.max(0, Math.min(1, (group.sweepProgress * group.sweepDuration
            - position * group.sweepDelay) / group.itemDuration)) : 1
    // Ease the last stretch of each item's travel into its own slot.
    readonly property real progress: phase * (2 - phase)
    x: sweeping ? Math.max(0, group.clipWidth - offset) * (1 - progress) : 0
}
