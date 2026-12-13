// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Services.Mpris

// MPRIS players visible to the session through Quickshell's public service.
// Unlike the dock's app-scoped adapter, the top panel needs the session-wide
// list: the service picks one player and only announces its own capabilities.
QtObject {
    id: root
    property bool active: false
    readonly property ObjectModel playerModel: Mpris.players
    readonly property var players: root.active && root.playerModel ? root.playerModel.values : []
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
    function loopStateName(player): string {
        if (!player || player.loopSupported !== true) return "none"
        switch (player.loopState) {
        case MprisLoopState.Track: return "track"
        case MprisLoopState.Playlist: return "playlist"
        default: return "none"
        }
    }
    function setLoopState(player, stateName: string): bool {
        if (!root.active || root.players.indexOf(player) < 0 || !player
            || player.canControl === false || player.loopSupported !== true) return false
        if (stateName === "track") player.loopState = MprisLoopState.Track
        else if (stateName === "playlist") player.loopState = MprisLoopState.Playlist
        else if (stateName === "none") player.loopState = MprisLoopState.None
        else return false
        return true
    }
    function setShuffle(player, enabled: bool): bool {
        if (!root.active || root.players.indexOf(player) < 0 || !player
            || player.canControl === false || player.shuffleSupported !== true) return false
        player.shuffle = enabled
        return true
    }
    function raisePlayer(player): bool {
        if (!root.active || root.players.indexOf(player) < 0 || !player || player.canRaise !== true)
            return false
        player.raise()
        return true
    }
    function playerKey(player): string {
        if (!player) return ""
        return String(player.dbusName || player.uniqueId || player.identity || "")
    }
    function playerDesktopEntry(player): string {
        if (!player) return ""
        return String(player.desktopEntry || "").trim()
    }
    function playerIconName(player): string {
        if (!player) return "multimedia-player"
        const entry = String(player.desktopEntry || "").trim().replace(/\.desktop$/i, "")
        if (entry.length > 0) return entry.toLowerCase()
        const dbus = String(player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./i, "")
        const base = dbus.split(".")[0].trim().toLowerCase()
        if (base.length > 0) return base
        const id = String(player.identity || "").trim().toLowerCase().replace(/\s+/g, "-")
        return id.length > 0 ? id : "multimedia-player"
    }
}
