// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import "../config"

// Coordinates native Punchi audio popup warnings without touching system volume,
// stacking popups, stealing keyboard focus, or emitting KDE notifications.
// Fires on:
//  1) System volume crossing above 100% from any source (Media, Control centre,
//     KDE Volume, keyboard media keys, mouse wheel), with hysteresis so it does
//     not repeat while staying > 100% and re-arms upon returning to <= 100%.
//  2) First explicit activation of a non-Off PunchiSound mode for this saved profile.
QtObject {
    id: root
    property var audio: null
    property var equalizer: null
    property PunchiShellSettings settings: null

    readonly property bool warningsEnabled: root.settings ? root.settings.audioWarningsEnabled === true : true
    readonly property bool audioReady: !!(root.audio && root.audio.ready)
    readonly property int audioPercent: root.audioReady ? Number(root.audio.percent || 0) : 0
    readonly property bool audioMuted: !!(root.audioReady && root.audio.muted)
    readonly property string audioNodeId: root.audioReady ? String(root.audio.nodeId || "") : ""

    property bool screenLocked: false
    onScreenLockedChanged: if (root.screenLocked) root.dismiss()
    property bool warningVisible: false
    property string warningKind: ""
    property int warningPercent: 100
    property int warningRevision: 0

    // Internal hysteresis & session guards.
    property bool overBoostArmed: true
    property bool soundModeWarned: false
    property bool initialized: false
    property string lastNodeId: ""

    function trigger(kind: string, percent: int): void {
        if (!root.warningsEnabled || root.screenLocked)
            return
        root.warningKind = kind
        root.warningPercent = percent
        root.warningRevision += 1
        root.warningVisible = true
    }

    function dismiss(): void {
        root.warningVisible = false
    }

    function evaluateVolume(): void {
        if (!root.initialized)
            return
        const changed = root.audioNodeId !== root.lastNodeId
        if (root.warningKind === "volume-boost" && (changed || !root.audioReady
                || root.audioMuted || root.audioPercent <= 100))
            root.dismiss()
        if (!root.audioReady) {
            root.lastNodeId = ""
            root.overBoostArmed = true
            return
        }
        if (changed) {
            root.lastNodeId = root.audioNodeId
            // Re-arm cleanly on output change when starting at or below 100%.
            root.overBoostArmed = (root.audioPercent <= 100)
            return
        }
        if (root.audioPercent <= 100) {
            root.overBoostArmed = true
            return
        }
        if (root.audioMuted)
            return
        if (root.warningVisible && root.warningKind === "volume-boost")
            root.warningPercent = root.audioPercent
        if (root.overBoostArmed) {
            root.overBoostArmed = false
            root.trigger("volume-boost", root.audioPercent)
        }
    }

    function onExplicitSoundModeActivated(mode: string): void {
        if (!mode || mode === "off" || root.soundModeWarned || (root.settings && root.settings.audioPrecautionsShown))
            return
        if (!root.warningsEnabled || root.screenLocked)
            return
        root.soundModeWarned = true
        if (root.settings)
            root.settings.audioPrecautionsShown = true
        root.trigger("sound-mode", root.audioPercent)
    }

    onAudioReadyChanged: evaluateVolume()
    onAudioNodeIdChanged: evaluateVolume()
    onAudioPercentChanged: evaluateVolume()
    onAudioMutedChanged: evaluateVolume()
    onWarningsEnabledChanged: {
        if (!root.warningsEnabled && root.warningVisible)
            root.dismiss()
    }

    readonly property Connections equalizerEvents: Connections {
        target: root.equalizer
        ignoreUnknownSignals: true
        function onExplicitSoundModeActivated(mode) {
            root.onExplicitSoundModeActivated(mode)
        }
    }

    Component.onCompleted: {
        root.lastNodeId = root.audioNodeId
        root.overBoostArmed = !root.audioReady || root.audioPercent <= 100
        root.initialized = true
    }
}
