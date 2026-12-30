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

    property bool eqEnabled: false
    property string preset: "flat"
    property var gains: EqPolicy.flatGains()
    readonly property real preampDb: EqPolicy.computePreampDb(root.gains)

    function loadProfileForTarget(): void {
        const node = root.targetNodeName
        const map = root.settings && root.settings.topBarMediaEqProfiles
            ? root.settings.topBarMediaEqProfiles : ({})
        if (EqPolicy.validNodeName(node) && Object.prototype.hasOwnProperty.call(map, node)) {
            const entry = EqPolicy.normalizeProfileEntry(map[node])
            root.eqEnabled = entry.enabled
            root.preset = entry.preset
            root.gains = entry.gains
        } else {
            root.eqEnabled = false
            root.preset = "flat"
            root.gains = EqPolicy.flatGains()
        }
        syncProvider(false)
    }

    function syncTargetOutput(): void {
        // setTargetOutput can synchronously emit availability changes and start DSP.
        root.switchingOutput = true
        if (root.provider && typeof root.provider.setEnabled === "function")
            root.provider.setEnabled(false)
        if (root.provider && typeof root.provider.setTargetOutput === "function") {
            root.provider.setTargetOutput(
                root.targetNodeName,
                root.targetDescription,
                root.targetChannels,
                root.targetProfileName)
        }
        root.switchingOutput = false
        loadProfileForTarget()
    }

    function syncProvider(ramp: bool): void {
        if (!root.provider || root.switchingOutput)
            return
        if (typeof root.provider.setGains === "function")
            root.provider.setGains(root.gains, ramp)
        const shouldEnable = root.optInEnabled && root.eqEnabled && root.available
        if (typeof root.provider.setEnabled === "function")
            root.provider.setEnabled(shouldEnable)
    }

    function saveCurrentProfile(): void {
        if (!root.settings || !EqPolicy.validNodeName(root.targetNodeName))
            return
        root.settings.setTopBarMediaEqProfile(
            root.targetNodeName, root.eqEnabled, root.preset, root.gains)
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

    onTargetNodeNameChanged: syncTargetOutput()
    onTargetChannelsChanged: syncTargetOutput()
    onTargetProfileNameChanged: syncTargetOutput()
    onOptInEnabledChanged: syncProvider(false)
    onAvailableChanged: syncProvider(false)
    onProviderChanged: syncTargetOutput()
    Component.onCompleted: syncTargetOutput()
}
