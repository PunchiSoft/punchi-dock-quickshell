// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Thin QML adapter around Native.AudioEqualizerControl so services never
// import Punchi.Kde directly.
QtObject {
    id: root

    readonly property Native.AudioEqualizerControl control: Native.AudioEqualizerControl {}
    readonly property bool available: control.available
    readonly property bool virtualMachine: control.virtualMachine
    readonly property bool externalEqDetected: control.externalEqDetected
    readonly property string unavailableReason: control.unavailableReason
    readonly property string unsupportedModeLabel: control.unsupportedModeLabel
    readonly property bool enabled: control.enabled
    readonly property bool active: control.active
    readonly property bool headroomVerified: control.headroomVerified
    readonly property string soundMode: control.soundMode
    readonly property int intensity: control.intensity
    readonly property bool soundModeAvailable: control.soundModeAvailable
    readonly property bool limiterVerified: control.limiterVerified
    readonly property string activeSoundMode: control.activeSoundMode
    readonly property string targetNodeName: control.targetNodeName
    readonly property string targetDescription: control.targetDescription
    readonly property var gains: control.gains
    readonly property real reductionDb: control.reductionDb
    readonly property real preampDb: control.preampDb

    property var nodeNames: []
    onNodeNamesChanged: control.setRegistryNames(nodeNames)
    Component.onCompleted: control.setRegistryNames(nodeNames)

    function setEnabled(enabled: bool): void { control.setEnabled(enabled) }
    function setGains(gains: var, ramp: bool): void { control.setGains(gains, ramp) }
    function setBandGain(bandIndex: int, gainDb: real): void { control.setBandGain(bandIndex, gainDb) }
    function setOutputVolume(volume: real): void { control.setOutputVolume(volume) }
    function setSoundMode(mode: string, intensity: int): void { control.setSoundMode(mode, intensity) }
    function setTargetOutput(nodeName: string, description: string, channels: int, profileName: string): void {
        control.setTargetOutput(nodeName, description, channels, profileName)
    }
    function refreshEnvironment(): void { control.refreshEnvironment() }
}
