// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

QtObject {
    id: root
    property bool active: false
    readonly property Native.AudioMixer backend: Native.AudioMixer { active: root.active }
    readonly property bool available: backend.available
    readonly property string lastError: backend.lastError
    readonly property var outputs: backend.outputs
    readonly property var inputs: backend.inputs
    readonly property var playback: backend.playback
    readonly property var recording: backend.recording
    readonly property real normalVolume: backend.normalVolume
    readonly property real maximumVolume: backend.maximumVolume
    readonly property bool micTestAvailable: backend.micTestAvailable
    readonly property var micTestTarget: backend.micTestTarget
    readonly property bool micTestRecording: backend.micTestRecording
    readonly property bool micTestPlaying: backend.micTestPlaying
    readonly property bool micTestHasRecording: backend.micTestHasRecording
    readonly property real micTestLevel: backend.micTestLevel
    readonly property string micTestError: backend.micTestError
    function setVolume(target: QtObject, value: real): bool { return backend.setVolume(target,value) }
    function setMuted(target: QtObject, value: bool): bool { return backend.setMuted(target,value) }
    function setDefault(target: QtObject): bool { return backend.setDefault(target) }
    function openOptions(target: QtObject, kind: int, anchor: QtObject): bool { return backend.openOptions(target,kind,anchor) }
    function startMicTest(target: QtObject): bool { return backend.startMicTest(target) }
    function stopMicTest(): bool { return backend.stopMicTest() }
    function playMicTest(): bool { return backend.playMicTest() }
    function stopMicTestPlayback(): bool { return backend.stopMicTestPlayback() }
    function clearMicTest(): bool { return backend.clearMicTest() }
}
