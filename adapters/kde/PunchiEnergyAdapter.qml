// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Read-only Energy, PowerDevil and UPower boundary. The native control owns
// the session and system D-Bus connections; this adapter names the contract
// consumed by PunchiEnergyService.
QtObject {
    id: root
    property bool active: false
    readonly property Native.EnergyControl control: Native.EnergyControl {
        monitoring: root.active
    }
    readonly property bool available: root.control.available
    readonly property bool powerDevilAvailable: root.control.powerDevilAvailable
    readonly property bool upowerAvailable: root.control.upowerAvailable
    readonly property bool powerProfilesDaemonAvailable: root.control.powerProfilesDaemonAvailable
    readonly property bool powerProfilesAvailable: root.control.powerProfilesAvailable
    readonly property bool batteriesValid: root.control.batteriesValid
    readonly property bool powerProfileValid: root.control.powerProfileValid
    readonly property string lastError: root.control.lastError

    readonly property var profileChoices: root.control.profileChoices
    readonly property string currentProfile: root.control.currentProfile
    readonly property string configuredProfile: root.control.configuredProfile
    readonly property string performanceInhibitedReason: root.control.performanceInhibitedReason
    readonly property string performanceDegradedReason: root.control.performanceDegradedReason
    readonly property var profileHolds: root.control.profileHolds
    readonly property bool tlpInstalled: root.control.tlpInstalled
    readonly property bool profilePending: root.control.profilePending
    readonly property string profileError: root.control.profileError

    readonly property var batteries: root.control.batteries
    readonly property bool hasBatteries: root.control.hasBatteries
    readonly property bool hasInternalBatteries: root.control.hasInternalBatteries
    readonly property bool hasCumulative: root.control.hasCumulative
    readonly property int percent: root.control.percent
    readonly property bool percentKnown: root.control.percentKnown
    readonly property bool pluggedIn: root.control.pluggedIn
    readonly property string chargeState: root.control.chargeState
    readonly property int healthPercent: root.control.healthPercent
    readonly property bool healthKnown: root.control.healthKnown
    readonly property real remainingMsec: root.control.remainingMsec
    readonly property int chargeStartThreshold: root.control.chargeStartThreshold
    readonly property int chargeStopThreshold: root.control.chargeStopThreshold
    readonly property bool conservationModeEnabled: root.control.conservationModeEnabled

    readonly property bool lidPresent: root.control.lidPresent
    readonly property bool triggersLidAction: root.control.triggersLidAction
    readonly property bool inhibitsLidAction: root.control.inhibitsLidAction
    readonly property bool hasAnyInhibition: root.control.hasAnyInhibition
    readonly property var requestedInhibitions: root.control.requestedInhibitions
    readonly property bool manualInhibitionAvailable: root.control.manualInhibitionAvailable
    readonly property bool manuallyInhibited: root.control.manuallyInhibited
    readonly property string manualInhibitionApplicationId: root.control.manualInhibitionApplicationId
    readonly property bool inhibitionPending: root.control.inhibitionPending
    readonly property string inhibitionError: root.control.inhibitionError

    signal profileOperationFinished(string profile, bool success, string error)
    signal inhibitionOperationFinished(bool inhibited, bool success, string error)

    readonly property Connections controlSignals: Connections {
        target: root.control
        function onProfileOperationFinished(profile: string, success: bool, error: string): void {
            root.profileOperationFinished(profile, success, error)
        }
        function onInhibitionOperationFinished(inhibited: bool, success: bool, error: string): void {
            root.inhibitionOperationFinished(inhibited, success, error)
        }
    }

    function refresh(): void { root.control.refresh() }
    function setProfile(profile: string): bool {
        return root.control.setProfile(profile)
    }
    function setManualInhibition(inhibited: bool, reason: string): bool {
        return root.control.setManualInhibition(inhibited, reason)
    }
}
