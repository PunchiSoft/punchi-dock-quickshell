// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// One session-wide MPRIS player for the top panel. A playing player wins by
// default unless the user cycled to another active player; the service never
// fabricates an action or capability the player did not announce.
QtObject {
    id: root
    property var provider: null
    property var positionOwners: []
    property string selectedPlayerKey: ""

    signal openPlayerFallbackRequested(string desktopEntry, string playerName)
    signal activatePlayerWindowRequested(string desktopEntry, string playerName)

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
    function keyFor(entry): string {
        if (!entry) return ""
        if (root.provider && typeof root.provider.playerKey === "function")
            return String(root.provider.playerKey(entry) || "")
        return String(entry.dbusName || entry.uniqueId || entry.identity || "")
    }
    readonly property var players: root.provider !== null
        ? root.provider.players : []
    readonly property int playerCount: root.players ? root.players.length : 0
    readonly property var player: {
        const list = root.players || []
        if (root.selectedPlayerKey.length > 0) {
            for (const entry of list) {
                if (entry && root.keyFor(entry) === root.selectedPlayerKey)
                    return entry
            }
        }
        for (const entry of list)
            if (entry && entry.isPlaying === true) return entry
        for (const entry of list)
            if (entry && entry.canControl !== false) return entry
        return list.length > 0 ? list[0] : null
    }
    readonly property int activePlayerIndex: {
        const list = root.players || []
        return root.player ? list.indexOf(root.player) : -1
    }
    readonly property bool available: root.player !== null
    readonly property bool positionSupported: root.available && root.player.positionSupported === true
    readonly property real position: root.positionSupported ? Math.max(0, Number(root.player.position) || 0) : 0
    readonly property real length: root.available && root.player.lengthSupported === true
        ? Math.max(0, Number(root.player.length) || 0) : 0
    readonly property bool canSeek: root.available && root.player.canControl !== false
        && root.player.canSeek === true && root.positionSupported && root.length > 0
    readonly property var trackKey: root.available ? root.player.uniqueId : null
    readonly property string artwork: {
        const value = root.available ? String(root.player.trackArtUrl || "").trim() : ""
        if (value.length === 0 || value.length > 2048 || /[\u0000-\u001f\u007f]/.test(value))
            return ""
        return /^(file:\/\/\/|https:\/\/)/i.test(value) ? value : ""
    }
    readonly property bool playing: root.available && root.player.isPlaying === true
    readonly property string playbackStatus: !root.available ? "stopped"
        : root.provider && typeof root.provider.playbackStatus === "function"
        ? root.provider.playbackStatus(root.player) : root.playing ? "playing" : "stopped"
    readonly property string iconName: "media-playback-" + root.playbackStatus
    readonly property string title: root.available
        ? String(root.player.trackTitle || root.player.identity || "") : ""
    readonly property string artist: root.available
        ? String(root.player.trackArtist || "") : ""
    readonly property string album: root.available
        ? String(root.player.trackAlbum || "") : ""
    readonly property string playerName: root.available
        ? String(root.player.identity || "") : ""
    readonly property string desktopEntry: root.available
        ? (root.provider && typeof root.provider.playerDesktopEntry === "function"
            ? String(root.provider.playerDesktopEntry(root.player) || "")
            : String(root.player.desktopEntry || ""))
        : ""
    readonly property string playerIconName: {
        if (!root.available) return "multimedia-player"
        if (root.provider && typeof root.provider.playerIconName === "function")
            return String(root.provider.playerIconName(root.player) || "multimedia-player")
        const entry = root.desktopEntry.replace(/\.desktop$/i, "").trim().toLowerCase()
        if (entry.length > 0) return entry
        const name = root.playerName.trim().toLowerCase().replace(/\s+/g, "-")
        return name.length > 0 ? name : "multimedia-player"
    }
    readonly property string statusText: root.artist.length > 0
        ? root.artist : root.playerName
    readonly property bool canPrevious: root.available && root.player.canControl !== false
        && root.player.canGoPrevious === true
    readonly property bool canNext: root.available && root.player.canControl !== false
        && root.player.canGoNext === true
    readonly property bool canPlayPause: root.available && root.player.canControl !== false
        && (root.playing ? root.player.canPause === true : root.player.canPlay === true)
    readonly property bool canRaise: root.available && root.player.canRaise === true
    readonly property bool canOpenApp: root.available
        && (root.canRaise || root.desktopEntry.length > 0 || root.playerName.length > 0)
    readonly property bool shuffleSupported: root.available && root.player.canControl !== false
        && root.player.shuffleSupported === true
    readonly property bool shuffle: root.shuffleSupported && root.player.shuffle === true
    readonly property bool loopSupported: root.available && root.player.canControl !== false
        && root.player.loopSupported === true
    readonly property string loopState: {
        if (!root.loopSupported) return "none"
        if (root.provider && typeof root.provider.loopStateName === "function")
            return String(root.provider.loopStateName(root.player) || "none")
        const raw = String(root.player.loopState || "none").toLowerCase()
        if (raw === "track" || raw === "1") return "track"
        if (raw === "playlist" || raw === "2") return "playlist"
        return "none"
    }

    function selectPlayer(key: string): void {
        root.selectedPlayerKey = String(key || "")
    }
    function cyclePlayer(): void {
        const list = root.players || []
        if (list.length <= 1) return
        const nextIndex = (Math.max(0, root.activePlayerIndex) + 1) % list.length
        root.selectedPlayerKey = root.keyFor(list[nextIndex])
    }
    function seekTo(current, key, seconds: real): bool {
        if (current !== root.player || key !== root.trackKey || !root.canSeek || !Number.isFinite(seconds)
            || !root.provider || typeof root.provider.seekTo !== "function") return false
        return root.provider.seekTo(current, Math.max(0, Math.min(root.length, seconds)))
    }
    function raisePlayer(): bool {
        if (!root.available) return false
        if (root.canRaise && root.provider && typeof root.provider.raisePlayer === "function") {
            if (root.provider.raisePlayer(root.player)) {
                if (root.desktopEntry.length > 0 || root.playerName.length > 0)
                    root.activatePlayerWindowRequested(root.desktopEntry, root.playerName)
                return true
            }
        }
        if (root.desktopEntry.length > 0 || root.playerName.length > 0) {
            root.openPlayerFallbackRequested(root.desktopEntry, root.playerName)
            return true
        }
        return false
    }
    function toggleShuffle(): bool {
        if (!root.shuffleSupported || !root.provider || typeof root.provider.setShuffle !== "function")
            return false
        return root.provider.setShuffle(root.player, !root.shuffle)
    }
    function cycleLoopState(): bool {
        if (!root.loopSupported || !root.provider || typeof root.provider.setLoopState !== "function")
            return false
        const next = root.loopState === "none" ? "playlist"
            : (root.loopState === "playlist" ? "track" : "none")
        return root.provider.setLoopState(root.player, next)
    }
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
