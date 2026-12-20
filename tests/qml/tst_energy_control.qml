// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../services"
import "../../modules/topbar"
import "../../config/PunchiPanelItems.js" as PanelItems

TestCase {
    id: test
    name: "EnergyControl"
    visible: true
    width: 480
    height: 640
    when: windowShown

    Component {
        id: providerComponent
        QtObject {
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
            property string configuredProfile: "balanced"
            property string performanceInhibitedReason: ""
            property string performanceDegradedReason: ""
            property var profileHolds: []
            property bool tlpInstalled: false
            property bool profilePending: false
            property string profileError: ""

            property var batteries: [{
                path: "/org/freedesktop/UPower/devices/battery_BAT0",
                type: "battery",
                isPrimary: true,
                present: true,
                powerSupply: true,
                vendor: "Test",
                model: "Cell",
                percent: 76,
                percentKnown: true,
                chargeState: "discharging",
                healthPercent: -1,
                healthKnown: false
            }]
            property bool hasBatteries: true
            property bool hasInternalBatteries: true
            property bool hasCumulative: true
            property int percent: 76
            property bool percentKnown: true
            property bool pluggedIn: false
            property string chargeState: "discharging"
            property int healthPercent: -1
            property bool healthKnown: false
            property real remainingMsec: 5400000
            property int chargeStartThreshold: 75
            property int chargeStopThreshold: 80
            property bool conservationModeEnabled: false

            property bool lidPresent: true
            property bool triggersLidAction: false
            property bool inhibitsLidAction: false
            property bool hasAnyInhibition: false
            property var requestedInhibitions: []
            property bool manualInhibitionAvailable: true
            property bool manuallyInhibited: false
            property string manualInhibitionApplicationId: ""
            property bool inhibitionPending: false
            property string inhibitionError: ""

            property string requestedProfile: ""
            property int profileCalls: 0
            property bool requestedManualInhibition: false
            property string requestedInhibitionReason: ""
            property int inhibitionCalls: 0

            function refresh(): void {}
            function setProfile(profileId: string): bool {
                profileCalls++
                requestedProfile = profileId
                currentProfile = profileId
                return true
            }
            function setManualInhibition(inhibited: bool, reason: string): bool {
                inhibitionCalls++
                requestedManualInhibition = inhibited
                requestedInhibitionReason = reason
                manuallyInhibited = inhibited
                return true
            }
        }
    }

    Component {
        id: serviceComponent
        PunchiEnergyService {}
    }

    Component {
        id: controlComponent
        PunchiTopBarEnergyControl {
            width: 360
        }
    }

    Component {
        id: tilesComponent
        PunchiControlCenterTiles {
            width: 360
        }
    }

    Component {
        id: buttonComponent
        PunchiTopBarButton {
            text: "Power and battery"
            iconName: "speedometer"
            showLabel: false
        }
    }

    function findByObjectName(item, name) {
        if (!item) return null
        if (item.objectName === name) return item
        const kids = item.children || []
        for (let i = 0; i < kids.length; ++i) {
            const match = findByObjectName(kids[i], name)
            if (match) return match
        }
        return null
    }

    function test_profileButtonsFitTheirLabels(): void {
        const provider = createTemporaryObject(providerComponent, test)
        const service = createTemporaryObject(serviceComponent, test, { provider: provider })
        // The energy balloon is 21 grid units wide; its content is narrower still.
        const control = createTemporaryObject(controlComponent, test, { control: service })
        for (const width of [240, 300, 360, 600]) {
            control.width = width
            waitForRendering(control)
            const selector = findByObjectName(control, "energyProfileSelector")
            verify(selector !== null)
            for (const id of ["power-saver", "balanced", "performance"]) {
                const button = findByObjectName(control, "energyProfileButton-" + id)
                verify(button !== null, id)
                // The full icon and label must fit: nothing clipped or spilling out.
                verify(button.width + 0.5 >= button.implicitWidth,
                    id + " at " + width + ": " + button.width + " < " + button.implicitWidth)
                const right = button.mapToItem(control, button.width, 0).x
                verify(right <= control.width + 0.5, id + " leaves the card at " + width)
            }
            // A card wide enough for every label keeps the compact single row.
            const first = findByObjectName(control, "energyProfileButton-power-saver")
            const last = findByObjectName(control, "energyProfileButton-performance")
            compare(first.y === last.y, selector.rowWidth <= selector.width, "row layout at " + width)
        }
        verify(findByObjectName(control, "energyProfileButton-power-saver").y
            === findByObjectName(control, "energyProfileButton-performance").y, "600 px keeps one row")
    }
    function test_profilesBatteryAndApprovedNotices(): void {
        const provider = createTemporaryObject(providerComponent, test)
        const service = createTemporaryObject(serviceComponent, test, { provider: provider })
        const control = createTemporaryObject(controlComponent, test, { control: service })
        waitForRendering(control)

        compare(service.iconName, "battery-080-symbolic")
        compare(service.statusText, "76% · 1h 30m")
        verify(service.autoRelevant)

        const balancedBtn = findByObjectName(control, "energyProfileButton-balanced")
        const perfBtn = findByObjectName(control, "energyProfileButton-performance")
        verify(balancedBtn !== null && balancedBtn.checked)
        verify(perfBtn !== null && perfBtn.enabled)

        mouseClick(perfBtn)
        compare(provider.profileCalls, 1)
        compare(provider.requestedProfile, "performance")
        verify(perfBtn.checked)

        provider.performanceInhibitedReason = "lap-detected"
        const perfBtnAfter = findByObjectName(control, "energyProfileButton-performance")
        verify(perfBtnAfter !== null && !perfBtnAfter.enabled)
        const inhibitedLabel = findByObjectName(control, "energyPerformanceInhibitedLabel")
        verify(inhibitedLabel.visible)

        const healthLabel = findByObjectName(control, "energyBatteryHealth-0")
        compare(healthLabel.text, "Health: Unavailable")
        const limitLabel = findByObjectName(control, "energyChargeLimitLabel")
        verify(limitLabel.visible)
        compare(limitLabel.text, "Charging limited between 75% and 80%.")

        const manualSwitch = findByObjectName(control, "energyManualInhibitionSwitch")
        const manualIcon = findByObjectName(control, "energyManualInhibitionIcon")
        const warningLabel = findByObjectName(control, "energyManualInhibitionWarning")
        verify(manualIcon !== null)
        compare(manualIcon.source, "system-suspend-uninhibited-symbolic")
        verify(!warningLabel.visible)
        mouseClick(manualSwitch)
        compare(provider.inhibitionCalls, 1)
        compare(provider.requestedManualInhibition, true)
        compare(service.iconName, "system-suspend-inhibited-symbolic")
        compare(manualIcon.source, "system-suspend-inhibited-symbolic")
        verify(warningLabel.visible)
        compare(warningLabel.text, "This will result in higher energy consumption.")

        const lidNote = findByObjectName(control, "energyLidInhibitionNote")
        verify(!lidNote.visible)
        provider.inhibitsLidAction = true
        verify(lidNote.visible)
        compare(lidNote.text, "Your laptop is configured not to sleep when closing the lid while an external monitor is connected.")
    }

    function test_desktopNoBatteryAndExternalInhibitions(): void {
        const provider = createTemporaryObject(providerComponent, test, {
            batteries: [],
            hasBatteries: false,
            hasInternalBatteries: false,
            hasCumulative: false,
            percent: -1,
            percentKnown: false,
            chargeState: "unknown",
            requestedInhibitions: [
                { what: "sleep", who: "org.quickshell", why: "Bloqueando suspensión manualmente", mode: "block", active: true, allowed: true },
                { what: "idle", who: "org.quickshell", why: "Bloqueando suspensión manualmente", mode: "block", active: true, allowed: true },
                { what: "sleep", who: "Firefox", why: "Playing video", mode: "block", active: true, allowed: true },
                { what: "idle", who: "Okular", why: "Presentation mode", mode: "block", active: true, allowed: true },
                { what: "sleep", who: "InactiveApp", why: "Should be ignored", mode: "block", active: false, allowed: true }
            ],
            manuallyInhibited: true,
            manualInhibitionApplicationId: "org.quickshell"
        })
        const service = createTemporaryObject(serviceComponent, test, { provider: provider })
        const control = createTemporaryObject(controlComponent, test, { control: service })
        waitForRendering(control)

        compare(service.iconName, "system-suspend-inhibited-symbolic")
        // Own sleep+idle entries matched by verified ownership (not reason text)
        // and inactive entry filtered out; only Firefox (sleep) + Okular (screen) remain.
        compare(service.activeExternalInhibitions.length, 2)
        compare(service.activeExternalInhibitions[0].appName, "Firefox")
        compare(service.activeExternalInhibitions[0].what, "sleep")
        compare(service.activeExternalInhibitions[1].appName, "Okular")
        compare(service.activeExternalInhibitions[1].what, "screen")

        const repeater = findByObjectName(control, "energyExternalInhibitionsRepeater")
        verify(repeater !== null)
        compare(repeater.count, 2)
        compare(repeater.itemAt(0).text, "Firefox is blocking sleep: Playing video")
        compare(repeater.itemAt(1).text, "Okular is blocking screen locking: Presentation mode")
        const warningLabel = findByObjectName(control, "energyManualInhibitionWarning")
        verify(warningLabel.visible)

        const batteriesSection = findByObjectName(control, "energyBatteriesSection")
        verify(!batteriesSection.visible)

        // Release Punchi's manual inhibition while external inhibition remains.
        provider.requestedInhibitions = [
            { what: "sleep", who: "Firefox", why: "Playing video", mode: "block", active: true, allowed: true }
        ]
        provider.manuallyInhibited = false
        provider.manualInhibitionApplicationId = ""
        compare(service.activeExternalInhibitions.length, 1)
        compare(repeater.count, 1)
        compare(repeater.itemAt(0).text, "Firefox is blocking sleep: Playing video")

        provider.currentProfile = "power-saver"
        compare(service.iconName, "battery-profile-powersave-symbolic")
        verify(service.autoRelevant)

        provider.currentProfile = "balanced"
        verify(!service.autoRelevant)
    }

    function test_unavailableStateAndFocusNavigation(): void {
        const provider = createTemporaryObject(providerComponent, test, {
            available: false,
            powerDevilAvailable: false,
            upowerAvailable: false,
            powerProfilesAvailable: false,
            batteriesValid: false
        })
        const service = createTemporaryObject(serviceComponent, test, { provider: provider })
        const control = createTemporaryObject(controlComponent, test, { control: service })
        waitForRendering(control)

        const unavailableLabel = findByObjectName(control, "energyUnavailableLabel")
        verify(unavailableLabel.visible)
        compare(unavailableLabel.text, "Unavailable")

        let backCount = 0
        let settingsCount = 0
        control.backRequested.connect(() => { backCount++ })
        control.settingsRequested.connect(() => { settingsCount++ })

        control.focusFirst()
        const backBtn = findByObjectName(control, "energyDetailBack")
        verify(backBtn.activeFocus)
        mouseClick(backBtn)
        compare(backCount, 1)

        const settingsBtn = findByObjectName(control, "energyDetailSettings")
        mouseClick(settingsBtn)
        compare(settingsCount, 1)
    }

    function test_inhibitionShortcutAndMiddleClick(): void {
        const provider = createTemporaryObject(providerComponent, test)
        const service = createTemporaryObject(serviceComponent, test, { provider: provider })
        const tiles = createTemporaryObject(tilesComponent, test, {energyControl: service})
        waitForRendering(tiles)
        compare(findByObjectName(tiles, "controlCenterTile-energy"), null)

        const btn = createTemporaryObject(buttonComponent, test)
        waitForRendering(btn)
        let middleCount = 0
        btn.middleClicked.connect(() => { middleCount++ })
        mouseClick(btn, btn.width / 2, btn.height / 2, Qt.MiddleButton)
        compare(middleCount, 1)

        // Direct sleep/screen-lock inhibition tile toggles manual inhibition without opening detail.
        const inhibitTile = findByObjectName(tiles, "controlCenterTile-inhibit")
        verify(tiles.focusTileById("inhibit"))
        waitForRendering(tiles)
        verify(inhibitTile !== null && inhibitTile.visible && inhibitTile.enabled)
        compare(inhibitTile.inhibitActive, false)
        compare(inhibitTile.Accessible.checkable, true)
        compare(inhibitTile.Accessible.checked, false)
        mouseClick(inhibitTile)
        compare(provider.inhibitionCalls, 1)
        compare(provider.requestedManualInhibition, true)
        compare(inhibitTile.inhibitActive, true)
        compare(inhibitTile.Accessible.checked, true)

        provider.inhibitionPending = true
        compare(inhibitTile.enabled, false)
        provider.inhibitionPending = false
        provider.manualInhibitionAvailable = false
        compare(inhibitTile.enabled, false)
    }
}
