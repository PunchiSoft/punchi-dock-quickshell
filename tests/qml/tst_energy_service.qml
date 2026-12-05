// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services"

TestCase {
    id: test
    name: "EnergyService"

    QtObject {
        id: fakeProvider
        property bool available: true
        property bool powerDevilAvailable: true
        property bool upowerAvailable: true
        property bool powerProfilesDaemonAvailable: true
        property bool powerProfilesAvailable: true
        property bool batteriesValid: true
        property bool powerProfileValid: true
        property string lastError: ""
        property var profileChoices: ["power-saver", "balanced", "performance"]
        property string currentProfile: "balanced"
        property string configuredProfile: ""
        property string performanceInhibitedReason: ""
        property string performanceDegradedReason: ""
        property var profileHolds: []
        property bool tlpInstalled: false
        property var batteries: [{
            path: "/org/freedesktop/UPower/devices/battery_BAT1",
            type: "battery",
            isPrimary: true,
            present: true,
            powerSupply: true,
            percent: 96,
            percentKnown: true,
            healthPercent: 95,
            healthKnown: true,
            chargeState: "fullyCharged",
            vendor: "Sunwoda",
            model: "L23D4PK42023"
        }]
        property bool hasBatteries: true
        property bool hasInternalBatteries: true
        property bool hasCumulative: true
        property int percent: 96
        property bool percentKnown: true
        property bool pluggedIn: true
        property string chargeState: "fullyCharged"
        property int healthPercent: 95
        property bool healthKnown: true
        property real remainingMsec: 0
        property int chargeStartThreshold: 0
        property int chargeStopThreshold: 100
        property bool conservationModeEnabled: false
        property bool lidPresent: true
        property bool triggersLidAction: true
        property bool inhibitsLidAction: false
        property bool hasAnyInhibition: false
        property var requestedInhibitions: []
        property bool profilePending: false
        property string profileError: ""
        property bool manualInhibitionAvailable: true
        property bool manuallyInhibited: false
        property string manualInhibitionApplicationId: ""
        property bool inhibitionPending: false
        property string inhibitionError: ""
        property int refreshCalls: 0
        property var setProfileCalls: []
        property var inhibitionCalls: []
        function refresh() { refreshCalls++ }
        function setProfile(profile) { setProfileCalls.push(profile); return true }
        function setManualInhibition(inhibited, reason) {
            inhibitionCalls.push({inhibited: inhibited, reason: reason})
            return true
        }
    }

    PunchiEnergyService {
        id: service
        provider: fakeProvider
    }

    function resetProvider() {
        fakeProvider.available = true
        fakeProvider.powerDevilAvailable = true
        fakeProvider.upowerAvailable = true
        fakeProvider.powerProfilesDaemonAvailable = true
        fakeProvider.powerProfilesAvailable = true
        fakeProvider.batteriesValid = true
        fakeProvider.powerProfileValid = true
        fakeProvider.profileChoices = ["power-saver", "balanced", "performance"]
        fakeProvider.currentProfile = "balanced"
        fakeProvider.configuredProfile = ""
        fakeProvider.performanceInhibitedReason = ""
        fakeProvider.hasBatteries = true
        fakeProvider.hasInternalBatteries = true
        fakeProvider.hasCumulative = true
        fakeProvider.percent = 96
        fakeProvider.percentKnown = true
        fakeProvider.pluggedIn = true
        fakeProvider.chargeState = "fullyCharged"
        fakeProvider.healthPercent = 95
        fakeProvider.healthKnown = true
        fakeProvider.chargeStopThreshold = 100
        fakeProvider.inhibitsLidAction = false
        fakeProvider.profilePending = false
        fakeProvider.profileError = ""
        fakeProvider.manualInhibitionAvailable = true
        fakeProvider.manuallyInhibited = false
        fakeProvider.inhibitionPending = false
        fakeProvider.inhibitionError = ""
        fakeProvider.setProfileCalls = []
        fakeProvider.inhibitionCalls = []
        fakeProvider.batteries = [{
            path: "/org/freedesktop/UPower/devices/battery_BAT1",
            type: "battery",
            isPrimary: true,
            present: true,
            powerSupply: true,
            percent: 96,
            percentKnown: true,
            healthPercent: 95,
            healthKnown: true,
            chargeState: "fullyCharged",
            vendor: "Sunwoda",
            model: "L23D4PK42023"
        }]
    }

    function test_announcedProfilesAndPrimaryBatteryLabels() {
        resetProvider()
        compare(service.profiles.length, 3)
        compare(service.profiles[0].label, "Power Save")
        compare(service.profiles[1].label, "Balanced")
        compare(service.profiles[2].label, "Performance")
        verify(service.activeProfileValid)
        compare(service.activeProfileLabel, "Balanced")
        compare(service.defaultProfile, "balanced")
        verify(service.isInDefaultProfile)
        compare(service.percentText, "96%")
        compare(service.healthText, "95%")
        compare(service.chargeStateLabel, "Fully Charged")
        // Primary power supply battery hides cryptic vendor/model serials.
        compare(service.batteries.length, 1)
        compare(service.batteries[0].name, "Battery")
    }

    function test_unknownProfileAndMissingHealthStayUnavailable() {
        resetProvider()
        fakeProvider.currentProfile = "custom-unknown"
        fakeProvider.healthPercent = -1
        fakeProvider.healthKnown = false
        verify(!service.activeProfileValid)
        compare(service.activeProfile, "")
        compare(service.activeProfileLabel, "Unavailable")
        verify(!service.healthKnown)
        compare(service.healthText, "Unavailable")
    }

    function test_noBatteryAndChargeThresholdFlags() {
        resetProvider()
        fakeProvider.chargeStopThreshold = 80
        verify(service.hasChargeLimit)

        fakeProvider.hasBatteries = false
        fakeProvider.hasInternalBatteries = false
        fakeProvider.hasCumulative = false
        fakeProvider.batteries = []
        verify(!service.hasBatteries)
        compare(service.percentText, "Unavailable")
        compare(service.healthText, "Unavailable")
        compare(service.chargeStateLabel, "Unavailable")
    }

    function test_providerLossClearsStateAndRefreshForwards() {
        resetProvider()
        service.refresh()
        compare(fakeProvider.refreshCalls, 1)

        fakeProvider.powerProfilesAvailable = false
        fakeProvider.upowerAvailable = false
        fakeProvider.available = false
        verify(!service.valid)
        compare(service.profiles.length, 0)
        compare(service.batteries.length, 0)
        compare(service.activeProfileLabel, "Unavailable")
    }

    function test_profileAndInhibitionActionsRespectAvailabilityAndGuards() {
        resetProvider()
        verify(service.setProfile("power-saver"))
        compare(fakeProvider.setProfileCalls, ["power-saver"])

        fakeProvider.performanceInhibitedReason = "lap-detected"
        verify(!service.setProfile("performance"))
        compare(fakeProvider.setProfileCalls, ["power-saver"])

        fakeProvider.performanceInhibitedReason = ""
        fakeProvider.profileChoices = ["power-saver", "balanced"]
        verify(!service.setProfile("performance"))
        verify(!service.setProfile("unknown-profile"))

        fakeProvider.profilePending = true
        verify(!service.setProfile("balanced"))

        verify(service.setManualInhibition(true))
        compare(fakeProvider.inhibitionCalls.length, 1)
        compare(fakeProvider.inhibitionCalls[0].inhibited, true)
        verify(fakeProvider.inhibitionCalls[0].reason.length > 0)

        fakeProvider.manualInhibitionAvailable = false
        verify(!service.setManualInhibition(true))
    }

    function test_requestedInhibitionsFilterOwnPairByOwnershipAndPreserveExternal() {
        resetProvider()
        fakeProvider.manuallyInhibited = true
        fakeProvider.manualInhibitionApplicationId = "org.quickshell"
        fakeProvider.requestedInhibitions = [
            { what: "sleep", who: "org.quickshell", why: "Translated reason", active: true },
            { what: "idle", who: "org.quickshell", why: "Translated reason", active: true },
            { what: "sleep", who: "org.mozilla.firefox", why: "Playing audio", active: true },
            { what: "idle", who: "vlc", why: "Fullscreen", active: false }
        ]
        compare(service.activeExternalInhibitions.length, 1)
        compare(service.activeExternalInhibitions[0].appName, "org.mozilla.firefox")
        compare(service.activeExternalInhibitions[0].reason, "Playing audio")
        compare(service.activeExternalInhibitions[0].what, "sleep")
    }
}
