// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell.Services.Mpris

// MPRIS players visible to the session through Quickshell's public service.
// Unlike the dock's app-scoped adapter, the top panel needs the session-wide
// list: the service picks one player and only announces its own capabilities.
QtObject {
    id: root
    property bool active: false
    readonly property var players: {
        const model = Mpris.players
        return root.active && model && model.values ? model.values : []
    }
    readonly property int count: root.players.length
    // Emit Quickshell's MPRIS positionChanged() signal on demand so bound consumers
    // re-read player.position during bounded 1-second active playback sampling.
    function refreshPosition(player): bool {
        if (!root.active || !player || player.positionSupported !== true) return false
        player.positionChanged()
        return true
    }
    function seekTo(player, seconds: real): bool {
        if (!root.active || root.players.indexOf(player) < 0 || !player.canSeek || player.canControl === false
            || !player.positionSupported || !Number.isFinite(seconds)) return false
        player.position = seconds
        return true
    }
    function playbackStatus(player): string {
        if (!player) return "stopped"
        switch (player.playbackState) {
        case MprisPlaybackState.Playing: return "playing"
        case MprisPlaybackState.Paused: return "paused"
        default: return "stopped"
        }
    }
}
