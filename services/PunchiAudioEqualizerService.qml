// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import "../config"
import "../config/PunchiAudioEqualizerPolicy.js" as EqPolicy

// Reactive service coordinating per-output 6-band EQ profiles with the active
// stereo playback sink and the native PipeWire filter-chain adapter.
QtObject {
    id: root
    property var provider: null
    property var audioProvider: null
    property PunchiShellSettings settings: null

    readonly property bool optInEnabled: !!(root.settings && root.settings.topBarClockMediaEqualizerEnabled)
    readonly property bool virtualMachine: !!(root.provider && root.provider.virtualMachine)
    readonly property bool externalEqDetected: !!(root.provider && root.provider.externalEqDetected)
    readonly property bool profileWritable: {
        if (!root.settings || !EqPolicy.validNodeName(root.targetNodeName)) return false
        const profiles = root.settings.topBarMediaEqProfiles
        return Object.prototype.hasOwnProperty.call(profiles, root.targetNodeName)
            || Object.keys(profiles).length < EqPolicy.maximumProfiles
    }
    readonly property bool available: !!(root.provider && root.provider.available && root.profileWritable)
    property bool switchingOutput: false
    readonly property string unavailableReason: root.provider ? String(root.provider.unavailableReason || "") : "no-pipewire"
    readonly property string unsupportedModeLabel: root.provider ? String(root.provider.unsupportedModeLabel || "") : ""
    readonly property bool active: !!(root.provider && root.provider.active)
    readonly property bool headroomVerified: !!(root.provider && root.provider.headroomVerified)
    readonly property bool limiterVerified: !!(root.provider && root.provider.limiterVerified)
    readonly property bool soundModeAvailable: !!(root.provider && root.provider.soundModeAvailable)
    readonly property string activeSoundMode: root.provider && root.provider.activeSoundMode
        ? String(root.provider.activeSoundMode) : EqPolicy.defaultSoundMode
    readonly property string colorMode: root.settings
        ? EqPolicy.normalizeColorMode(root.settings.topBarMediaEqColorMode)
        : EqPolicy.defaultColorMode
    readonly property string customColor: root.settings
        ? EqPolicy.normalizeHexColor(root.settings.topBarMediaEqCustomColor)
        : EqPolicy.defaultCustomColor

    readonly property string targetNodeName: root.audioProvider && root.audioProvider.ready
        ? String(root.audioProvider.nodeName || "") : ""
    readonly property string targetDescription: root.audioProvider && root.audioProvider.ready
        ? String(root.audioProvider.description || root.targetNodeName) : ""
    readonly property int targetChannels: root.audioProvider && root.audioProvider.ready
        ? Number(root.audioProvider.channelCount ?? 2) : 0
    readonly property string targetProfileName: root.audioProvider && root.audioProvider.ready
        ? String(root.audioProvider.profileName || "") : ""
    readonly property string targetPortName: root.audioProvider && root.audioProvider.ready
        ? String(root.audioProvider.portName || "") : ""

    property bool eqEnabled: false
    property string preset: "flat"
    property var gains: EqPolicy.flatGains()
    property string soundMode: EqPolicy.defaultSoundMode
    property int intensity: EqPolicy.defaultIntensity
    readonly property real outputVolume: root.audioProvider && root.audioProvider.ready
        ? Number(root.audioProvider.volume ?? 1) : 1
    function updateOutputVolume(): void {
        if (root.provider && typeof root.provider.setOutputVolume === "function")
            root.provider.setOutputVolume(root.outputVolume)
    }
    onOutputVolumeChanged: updateOutputVolume()
    property string lastNodeName: ""
    property string lastPortName: ""
    readonly property real reductionDb: root.activeSoundMode !== "off" && root.provider
        ? Number(root.provider.reductionDb || 0) : 0
    readonly property real preampDb: root.activeSoundMode !== "off" && root.provider
        ? Number(root.provider.preampDb) : EqPolicy.computePreampDb(root.gains)

    signal explicitSoundModeActivated(string mode)

    function loadProfileForTarget(portChangedOnSameNode: bool): void {
        const node = root.targetNodeName
        const map = root.settings && root.settings.topBarMediaEqProfiles
            ? root.settings.topBarMediaEqProfiles : ({})
        if (EqPolicy.validNodeName(node) && Object.prototype.hasOwnProperty.call(map, node)) {
            const entry = EqPolicy.normalizeProfileEntry(map[node])
            root.eqEnabled = entry.enabled
            root.preset = entry.preset
            root.gains = entry.gains
            // When a shared ALSA node switches active port (e.g. internal speakers
            // to wired jack), default additional sound mode off until explicitly chosen.
            root.soundMode = portChangedOnSameNode ? EqPolicy.defaultSoundMode : entry.soundMode
            root.intensity = entry.intensity
        } else {
            root.eqEnabled = false
            root.preset = "flat"
            root.gains = EqPolicy.flatGains()
            root.soundMode = EqPolicy.defaultSoundMode
            root.intensity = EqPolicy.defaultIntensity
        }
        syncProvider(false)
    }

    function syncTargetOutput(): void {
        // setTargetOutput can synchronously emit availability changes and start DSP.
        const sameNode = root.lastNodeName.length > 0 && root.lastNodeName === root.targetNodeName
        const portChangedOnSameNode = sameNode && root.lastPortName !== root.targetPortName
        root.lastNodeName = root.targetNodeName
        root.lastPortName = root.targetPortName
        root.switchingOutput = true
        if (root.provider && typeof root.provider.setEnabled === "function")
            root.provider.setEnabled(false)
        if (root.provider && typeof root.provider.setTargetOutput === "function") {
            root.provider.setTargetOutput(
                root.targetNodeName,
                root.targetDescription,
                root.targetChannels,
                root.targetProfileName + (root.targetPortName ? " " + root.targetPortName : ""))
        }
        root.switchingOutput = false
        loadProfileForTarget(portChangedOnSameNode)
        // A second metadata change must not restore an effect from the old port.
        if (portChangedOnSameNode && root.profileWritable
                && Object.prototype.hasOwnProperty.call(root.settings.topBarMediaEqProfiles, root.targetNodeName))
            saveCurrentProfile()
    }

    function syncProvider(ramp: bool): void {
        if (!root.provider || root.switchingOutput)
            return
        if (typeof root.provider.setGains === "function")
            root.provider.setGains(root.gains, ramp)
        updateOutputVolume()
        if (typeof root.provider.setSoundMode === "function")
            root.provider.setSoundMode(root.soundMode, root.intensity)
        const shouldEnable = root.optInEnabled && root.eqEnabled && root.available
        if (typeof root.provider.setEnabled === "function")
            root.provider.setEnabled(shouldEnable)
    }

    function saveCurrentProfile(): void {
        if (!root.settings || !EqPolicy.validNodeName(root.targetNodeName))
            return
        root.settings.setTopBarMediaEqSoundProfile(
            root.targetNodeName,
            root.eqEnabled,
            root.preset,
            root.gains,
            root.soundMode,
            root.intensity)
    }

    function setEnabled(enabled: bool): void {
        if (enabled && !root.available) return
        const next = enabled === true
        if (root.eqEnabled === next)
            return
        root.eqEnabled = next
        saveCurrentProfile()
        syncProvider(true)
    }

    function setPreset(presetId: string): void {
        if (!root.profileWritable || !EqPolicy.validPreset(presetId))
            return
        root.preset = presetId
        if (presetId !== "custom")
            root.gains = EqPolicy.presetGains(presetId)
        saveCurrentProfile()
        syncProvider(true)
    }

    function setBandGain(bandIndex: int, gainDb: real): void {
        if (!root.profileWritable || bandIndex < 0 || bandIndex >= EqPolicy.bandCount)
            return
        const clamped = EqPolicy.clampGain(gainDb)
        const next = EqPolicy.normalizeGains(root.gains)
        if (Math.abs(next[bandIndex] - clamped) < 0.01)
            return
        next[bandIndex] = clamped
        root.gains = next
        root.preset = EqPolicy.detectPreset(next)
        saveCurrentProfile()
        if (root.provider && typeof root.provider.setBandGain === "function"
                && root.optInEnabled && root.eqEnabled && root.available) {
            root.provider.setBandGain(bandIndex, clamped)
        }
    }

    function resetFlat(): void {
        if (!root.profileWritable) return
        root.preset = "flat"
        root.gains = EqPolicy.flatGains()
        saveCurrentProfile()
        syncProvider(true)
    }

    function setSoundModeEnabled(enabled: bool): void {
        if (!enabled) {
            setSoundMode("off")
            return
        }
        if (!root.soundModeAvailable || !root.profileWritable || root.soundMode !== "off")
            return
        const profiles = root.settings.topBarMediaEqProfiles
        const entry = Object.prototype.hasOwnProperty.call(profiles, root.targetNodeName)
            ? EqPolicy.normalizeProfileEntry(profiles[root.targetNodeName]) : null
        setSoundMode(entry && entry.lastSoundMode ? entry.lastSoundMode : "auto")
    }

    function setSoundMode(mode: string): void {
        if (!root.profileWritable || !EqPolicy.validSoundMode(mode))
            return
        if (root.soundMode === mode)
            return
        root.soundMode = mode
        saveCurrentProfile()
        syncProvider(true)
        if (mode !== "off")
            root.explicitSoundModeActivated(mode)
    }

    function setIntensity(value: int): void {
        if (!root.profileWritable)
            return
        const clamped = EqPolicy.clampIntensity(value)
        if (root.intensity === clamped)
            return
        root.intensity = clamped
        saveCurrentProfile()
        syncProvider(true)
    }

    onTargetNodeNameChanged: syncTargetOutput()
    onTargetPortNameChanged: syncTargetOutput()
    onTargetChannelsChanged: syncTargetOutput()
    onTargetProfileNameChanged: syncTargetOutput()
    onOptInEnabledChanged: syncProvider(false)
    onAvailableChanged: syncProvider(false)
    onProviderChanged: syncTargetOutput()
    Component.onCompleted: syncTargetOutput()
}
