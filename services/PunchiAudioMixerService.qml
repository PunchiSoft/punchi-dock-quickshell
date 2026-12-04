// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Converts KDE's native units and rejects invalid intent before the adapter.
QtObject {
    id: root
    property var provider: null
    property var preferences: null
    readonly property bool available: !!(provider && provider.available)
    readonly property var outputs: available ? provider.outputs : null
    readonly property var inputs: available ? provider.inputs : null
    readonly property var playback: available ? provider.playback : null
    readonly property var recording: available ? provider.recording : null
    readonly property real normalVolume: available ? provider.normalVolume : 0
    readonly property int maximumPercent: available && preferences && preferences.boostEnabled
        ? Math.round(provider.maximumVolume / normalVolume * 100) : 100
    readonly property bool micTestAvailable: available && provider.micTestAvailable === true
    readonly property var micTestTarget: micTestAvailable ? (provider.micTestTarget || null) : null
    readonly property bool micTestRecording: micTestAvailable && provider.micTestRecording === true
    readonly property bool micTestPlaying: micTestAvailable && provider.micTestPlaying === true
    readonly property bool micTestHasRecording: micTestAvailable && provider.micTestHasRecording === true
    readonly property real micTestLevel: micTestAvailable && Number.isFinite(Number(provider.micTestLevel))
        ? Math.max(0, Math.min(1, Number(provider.micTestLevel))) : 0
    readonly property string micTestError: micTestAvailable && provider.micTestError ? String(provider.micTestError) : ""
    function percentageFor(target): int {
        return target && normalVolume > 0 ? Math.max(0,Math.round(Number(target.volume)/normalVolume*100)) : 0
    }
    function setPercent(target, value: real): bool {
        if (!available || !target || !Number.isFinite(value)) return false
        const ceiling = Math.min(Math.round(provider.maximumVolume/normalVolume*100),
            Math.max(maximumPercent,percentageFor(target)))
        return provider.setVolume(target,Math.round(Math.max(0,Math.min(ceiling,value))*normalVolume/100))
    }
    function toggleMuted(target): bool { return available && target ? provider.setMuted(target,!target.muted) : false }
    function setDefault(target): bool { return available && target ? provider.setDefault(target) : false }
    function openOptions(target, kind: int, anchor): bool { return available && target ? provider.openOptions(target,kind,anchor) : false }
    function startMicTest(target): bool {
        return micTestAvailable && target && typeof provider.startMicTest === "function"
            ? provider.startMicTest(target) : false
    }
    function stopMicTest(): bool {
        return micTestAvailable && typeof provider.stopMicTest === "function"
            ? provider.stopMicTest() : false
    }
    function playMicTest(): bool {
        return micTestAvailable && typeof provider.playMicTest === "function"
            ? provider.playMicTest() : false
    }
    function stopMicTestPlayback(): bool {
        return micTestAvailable && typeof provider.stopMicTestPlayback === "function"
            ? provider.stopMicTestPlayback() : false
    }
    function clearMicTest(): bool {
        return micTestAvailable && typeof provider.clearMicTest === "function"
            ? provider.clearMicTest() : false
    }
}
