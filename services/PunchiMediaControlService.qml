// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// One session-wide MPRIS player for the top panel. A playing player wins; when
// none is playing the first controllable player is shown so it can be started.
// The service re-resolves the player and its capabilities at every command and
// never fabricates an action the player did not announce.
QtObject {
    id: root
    property var provider: null
    property var positionOwners: []
    function observePosition(owner, enabled: bool): void {
        const next = root.positionOwners.filter(entry => entry !== owner)
        if (enabled && next.length < 32) next.push(owner)
        root.positionOwners = next
    }
    readonly property Timer positionSampling: Timer {
        interval: 1000
        repeat: true
        running: root.positionOwners.length > 0 && root.playing && root.positionSupported && root.length > 0
        onTriggered: if (root.provider && typeof root.provider.refreshPosition === "function")
            root.provider.refreshPosition(root.player)
    }
    readonly property bool positionSupported: root.available && root.player.positionSupported === true
    readonly property real position: root.positionSupported ? Math.max(0,Number(root.player.position) || 0) : 0
    readonly property real length: root.available && root.player.lengthSupported === true
        ? Math.max(0,Number(root.player.length) || 0) : 0
    readonly property bool canSeek: root.available && root.player.canControl !== false
        && root.player.canSeek === true && root.positionSupported && root.length > 0
    readonly property var trackKey: root.available ? root.player.uniqueId : null
    readonly property string artwork: {
        const value = root.available ? String(root.player.trackArtUrl || "") : ""
        return /^(file:|https?:|qrc:)/i.test(value) ? value : ""
    }
    function seekTo(current, key, seconds: real): bool {
        if (current !== root.player || key !== root.trackKey || !root.canSeek || !Number.isFinite(seconds)
            || !root.provider || typeof root.provider.seekTo !== "function") return false
        return root.provider.seekTo(current,Math.max(0,Math.min(root.length,seconds)))
    }
    readonly property var players: root.provider !== null
        ? root.provider.players : []
    readonly property var player: {
        const list = root.players || []
        for (const entry of list)
            if (entry && entry.isPlaying === true) return entry
        for (const entry of list)
            if (entry && entry.canControl !== false) return entry
        return list.length > 0 ? list[0] : null
    }
    readonly property bool available: root.player !== null
    readonly property bool playing: root.available && root.player.isPlaying === true
    readonly property string playbackStatus: !root.available ? "stopped"
        : root.provider && typeof root.provider.playbackStatus === "function"
        ? root.provider.playbackStatus(root.player) : root.playing ? "playing" : "stopped"
    readonly property string iconName: "media-playback-" + root.playbackStatus
    readonly property string title: root.available
        ? String(root.player.trackTitle || root.player.identity || "") : ""
    readonly property string artist: root.available
        ? String(root.player.trackArtist || "") : ""
    readonly property string playerName: root.available
        ? String(root.player.identity || "") : ""
    readonly property string statusText: root.artist.length > 0
        ? root.artist : root.playerName
    readonly property bool canPrevious: root.available && root.player.canControl !== false
        && root.player.canGoPrevious === true
    readonly property bool canNext: root.available && root.player.canControl !== false
        && root.player.canGoNext === true
    readonly property bool canPlayPause: root.available && root.player.canControl !== false
        && (root.playing ? root.player.canPause === true : root.player.canPlay === true)
    function dispatch(command: string): bool {
        const current = root.player
        if (!current || current.canControl === false) return false
        if (command === "previous") {
            if (current.canGoPrevious !== true) return false
            current.previous()
        } else if (command === "next") {
            if (current.canGoNext !== true) return false
            current.next()
        } else if (command === "play-pause") {
            const allowed = current.isPlaying === true
                ? current.canPause === true : current.canPlay === true
            if (!allowed) return false
            current.togglePlaying()
        } else {
            return false
        }
        return true
    }
}
