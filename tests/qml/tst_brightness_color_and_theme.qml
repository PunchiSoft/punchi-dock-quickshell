// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../modules/topbar"

TestCase {
    id: test
    name: "BrightnessColorAndTheme"
    visible: true
    width: 480
    height: 640
    when: windowShown

    Component {
        id: providerComponent
        QtObject {
            property var calls: []
            function setPercent(id: string, percent: int): bool {
                calls.push({id: id, percent: percent})
                return true
            }
        }
    }

    Component {
        id: brightnessComponent
        QtObject {
            property var provider: null
            property var displays: [
                { id: "eDP-1", label: "Built-in Screen", percent: 80, maximum: 100, internal: true },
                { id: "HDMI-A-1", label: "LG FULL HD", percent: 60, maximum: 100, internal: false }
            ]
        }
    }

    Component {
        id: kbComponent
        QtObject {
            property bool available: true
            property int percent: 50
            property int lastSet: -1
            function setPercent(v: int): bool { lastSet = v; percent = v; return true }
        }
    }

    Component {
        id: nlComponent
        QtObject {
            property bool available: true
            property bool enabled: false
            property bool running: false
            property bool inhibited: false
            property bool busy: false
            property int currentTemperature: 6500
            property int strength: 36
            property int mode: 0
            property bool allowResume: true
            property int enableCalls: 0
            property int inhibitCalls: 0
            property int setModeCalls: 0
            property var modeRequests: []
            property int previewCalls: 0
            property int lastPreviewStrength: -1
            property int setStrengthCalls: 0
            property int lastSetStrength: -1
            property int stopPreviewCalls: 0
            function setEnabled(v: bool): bool {
                enableCalls++
                enabled = v
                running = v
                currentTemperature = v ? 4500 : 6500
                return true
            }
            function setInhibited(v: bool): bool {
                inhibitCalls++
                if (!v && !allowResume) return false
                inhibited = v
                return true
            }
            function setMode(v: int): bool {
                setModeCalls++
                modeRequests.push(v)
                if (v !== 0 && v !== 1) return false
                mode = v
                return true
            }
            function previewStrength(v: int): bool { previewCalls++; lastPreviewStrength = v; return true }
            function setStrength(v: int): bool { setStrengthCalls++; lastSetStrength = v; strength = v; return true }
            function stopPreview(): void { stopPreviewCalls++ }
        }
    }

    Component {
        id: tmComponent
        QtObject {
            property bool available: true
            property bool darkMode: false
            property bool pending: false
            property string targetPackage: "Catppuccin-Mocha-Blue"
            property int toggleCalls: 0
            function toggle(): bool { toggleCalls++; darkMode = !darkMode; return true }
        }
    }

    Component {
        id: detailComponent
        PunchiTopBarBrightnessDetail { width: 360; reducedMotion: true }
    }

    Component {
        id: themeComponent
        PunchiTopBarThemeControl { width: 360 }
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

    function test_multiDisplayKeyboardAndNightLight(): void {
        const provider = createTemporaryObject(providerComponent, test)
        const brightness = createTemporaryObject(brightnessComponent, test, { provider: provider })
        const kb = createTemporaryObject(kbComponent, test)
        const nl = createTemporaryObject(nlComponent, test)

        const detail = createTemporaryObject(detailComponent, test, {
            brightness: brightness,
            keyboardBrightness: kb,
            nightLight: nl
        })
        verify(waitForRendering(detail))

        verify(findByObjectName(detail, "brightnessDisplayRow-0") !== null)
        verify(findByObjectName(detail, "brightnessDisplayRow-1") !== null)
        const kbSection = findByObjectName(detail, "keyboardBrightnessSection")
        verify(kbSection !== null && kbSection.visible)
        const nlStatus = findByObjectName(detail, "nightLightStatusLabel")
        const nlSwitch = findByObjectName(detail, "nightLightSwitch")
        const nlIntensity = findByObjectName(detail, "nightLightIntensitySection")
        const nlSlider = findByObjectName(detail, "nightLightStrengthSlider")
        const nlStrengthLabel = findByObjectName(detail, "nightLightStrengthLabel")
        const cfgBtn = findByObjectName(detail, "brightnessDetailSettings")
        const nlCfgBtn = findByObjectName(detail, "nightLightConfigureButton")
        const modeBar = findByObjectName(detail, "nightLightModeBar")
        const modeSchedule = findByObjectName(detail, "nightLightModeSchedule")
        const modeAlwaysOn = findByObjectName(detail, "nightLightModeAlwaysOn")
        const modePause = findByObjectName(detail, "nightLightModePause")
        const modeCaption = findByObjectName(detail, "nightLightModeCaption")
        const card = findByObjectName(detail, "nightLightControlsCard")
        const displaysCard = findByObjectName(detail, "brightnessDisplaysCard")
        verify(displaysCard !== null && displaysCard.visible)
        verify(nlCfgBtn !== null)
        verify(modeBar !== null && modeSchedule !== null && modeAlwaysOn !== null && modePause !== null && modeCaption !== null)

        // Initially Off: switch is visible and unchecked, drawer is hidden, header display settings button visible.
        compare(nlStatus.text, "Off")
        verify(nlSwitch.visible && !nlSwitch.checked)
        verify(!nlIntensity.visible)
        verify(cfgBtn.visible)

        // Turning Night Light on reveals the conditional drawer (slider, mode buttons, Night Light settings gear).
        mouseClick(nlSwitch)
        compare(nl.enableCalls, 1)
        verify(nl.enabled)
        verify(nlSwitch.checked)
        compare(nlStatus.text, "4500 K")
        verify(nlIntensity.visible)
        verify(waitForRendering(detail))
        verify(nlSlider.enabled)
        verify(nlCfgBtn.visible)
        verify(modeBar.visible && modeBar.height >= 24)
        verify(modeSchedule.visible && modeSchedule.height >= 20 && modeSchedule.width >= 40)
        verify(modeAlwaysOn.visible && modeAlwaysOn.height >= 20 && modeAlwaysOn.width >= 40)
        verify(modePause.visible && modePause.height >= 20 && modePause.width >= 30)
        verify(modeAlwaysOn.checked)
        verify(!modeSchedule.checked)
        verify(!modePause.checked)
        verify(modeCaption.text.length > 0)
        verify(findByObjectName(detail, "nightLightThermalTrack") !== null)
        const nlHandle = findByObjectName(detail, "nightLightStrengthHandle")
        verify(nlHandle !== null && nlHandle.visible)
        compare(nlHandle.width, nlHandle.height)
        verify(nlHandle.width >= 16)
        fuzzyCompare(nlHandle.radius, nlHandle.width / 2, 0.5)
        verify(cfgBtn.visible)
        compare(nlStrengthLabel.text, "36%")
        verify(card.width <= detail.width)

        // Switching Night Light mode between Schedule (1) and Always On (0) invokes setMode.
        mouseClick(modeSchedule)
        compare(nl.mode, 1)
        verify(modeSchedule.checked)
        verify(!modeAlwaysOn.checked)
        mouseClick(modeAlwaysOn)
        compare(nl.mode, 0)
        verify(modeAlwaysOn.checked)
        compare(nl.modeRequests.length, 2)
        compare(nl.modeRequests[0], 1)
        compare(nl.modeRequests[1], 0)

        // Adjusting intensity previews and commits the new strength.
        nlSlider.value = 60
        nlSlider.moved()
        compare(nl.previewCalls, 1)
        compare(nl.lastPreviewStrength, 60)
        compare(nl.setStrengthCalls, 1)
        compare(nl.lastSetStrength, 60)
        compare(nlStrengthLabel.text, "60%")

        // Rejected resume must leave switch unchecked, drawer visible with Pause selected and slider disabled.
        nl.inhibited = true
        nl.allowResume = false
        compare(nlStatus.text, "Paused")
        verify(nlIntensity.visible)
        verify(!nlSlider.enabled)
        verify(modePause.checked)
        verify(!nlSwitch.checked)
        verify(cfgBtn.visible)
        verify(nlCfgBtn.visible)
        mouseClick(nlSwitch)
        compare(nl.inhibitCalls, 1)
        verify(nl.inhibited)
        verify(!nlSwitch.checked)
        compare(nlStatus.text, "Paused")

        // Accepted resume restores active state and interactive slider.
        nl.allowResume = true
        mouseClick(nlSwitch)
        compare(nl.inhibitCalls, 2)
        verify(!nl.inhibited)
        verify(nlIntensity.visible)
        verify(nlSlider.enabled)
        verify(!modePause.checked)

        // Pause button toggles pause and resume directly.
        mouseClick(modePause)
        compare(nl.inhibitCalls, 3)
        verify(nl.inhibited)
        verify(!nlSlider.enabled)
        mouseClick(modePause)
        compare(nl.inhibitCalls, 4)
        verify(!nl.inhibited)
        verify(nlSlider.enabled)

        // Turning Night Light off hides the conditional drawer and keeps Display settings button visible.
        mouseClick(nlSwitch)
        compare(nl.enableCalls, 2)
        verify(!nl.enabled)
        verify(!nlIntensity.visible)
        verify(cfgBtn.visible)

        // Unavailable state reflects status, disables switch, and preserves Display settings route.
        nl.available = false
        compare(nlStatus.text, "Unavailable")
        verify(!nlSwitch.enabled)
        verify(cfgBtn.visible)

        // Narrow width fit check (260 px).
        nl.available = true
        nl.enabled = true
        detail.width = 260
        verify(waitForRendering(detail))
        verify(nlIntensity.visible)
        verify(card.implicitWidth <= detail.width || card.width <= detail.width)
        verify(cfgBtn.x + cfgBtn.width <= detail.width + 0.5)

        let backCount = 0
        let displaySettingsCount = 0
        let nightLightSettingsCount = 0
        detail.backRequested.connect(() => { backCount++ })
        detail.displaySettingsRequested.connect(() => { displaySettingsCount++ })
        detail.settingsRequested.connect(() => { nightLightSettingsCount++ })
        cfgBtn.forceActiveFocus(Qt.TabFocusReason)
        verify(cfgBtn.activeFocus)
        mouseClick(cfgBtn)
        compare(displaySettingsCount, 1)
        compare(nightLightSettingsCount, 0)
        mouseClick(nlCfgBtn)
        compare(nightLightSettingsCount, 1)
        mouseClick(findByObjectName(detail, "brightnessDetailBack"))
        compare(backCount, 1)
    }

    function test_syncDisplaysAndThermalNightLightDrawer(): void {
        const provider = createTemporaryObject(providerComponent, test)
        const brightness = createTemporaryObject(brightnessComponent, test, { provider: provider })
        const nl = createTemporaryObject(nlComponent, test)
        const detail = createTemporaryObject(detailComponent, test, {
            brightness: brightness,
            nightLight: nl,
            reducedMotion: false
        })
        verify(waitForRendering(detail))

        const syncBtn = findByObjectName(detail, "brightnessSyncToggle")
        const slider0 = findByObjectName(detail, "brightnessDisplaySlider-0")
        const slider1 = findByObjectName(detail, "brightnessDisplaySlider-1")
        verify(syncBtn !== null && syncBtn.visible && !syncBtn.checked)

        // With Sync off, adjusting display 0 updates only display 0.
        slider0.value = 55
        slider0.moved()
        compare(provider.calls.length, 1)
        compare(provider.calls[0].id, "eDP-1")
        compare(provider.calls[0].percent, 55)

        // Turning Sync on sends updates for all controllable displays.
        mouseClick(syncBtn)
        verify(syncBtn.checked)
        slider1.value = 72
        slider1.moved()
        compare(provider.calls.length, 3)
        compare(provider.calls[1].id, "eDP-1")
        compare(provider.calls[1].percent, 72)
        compare(provider.calls[2].id, "HDMI-A-1")
        compare(provider.calls[2].percent, 72)

        // Animated Night Light drawer expands and collapses smoothly when reducedMotion is false.
        const nlSwitch = findByObjectName(detail, "nightLightSwitch")
        const nlIntensity = findByObjectName(detail, "nightLightIntensitySection")
        verify(!nlIntensity.visible)
        mouseClick(nlSwitch)
        tryCompare(nlIntensity, "drawerProgress", 1)
        verify(nlIntensity.visible)
        mouseClick(nlSwitch)
        tryCompare(nlIntensity, "drawerProgress", 0)
        verify(!nlIntensity.visible)

        // Single-display layouts hide the Sync toggle.
        brightness.displays = [{ id: "eDP-1", label: "Built-in Screen", percent: 80, maximum: 100, internal: true }]
        verify(!syncBtn.visible)
    }

    function test_themeModeToggleAndSettings(): void {
        const tm = createTemporaryObject(tmComponent, test)
        const control = createTemporaryObject(themeComponent, test, { control: tm })
        verify(waitForRendering(control))

        const targetLabel = findByObjectName(control, "topBarThemeTargetLabel")
        compare(targetLabel.text, "Switch to Catppuccin-Mocha-Blue")

        const sw = findByObjectName(control, "topBarThemeSwitch")
        verify(!sw.checked)
        mouseClick(sw)
        compare(tm.toggleCalls, 1)
        verify(sw.checked)

        let settingsCount = 0
        control.settingsRequested.connect(() => { settingsCount++ })
        mouseClick(findByObjectName(control, "topBarThemeSettings"))
        compare(settingsCount, 1)
    }
}
