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
            property int enableCalls: 0
            property int inhibitCalls: 0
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
            function setInhibited(v: bool): bool { inhibitCalls++; inhibited = v; return true }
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
        PunchiTopBarBrightnessDetail { width: 360 }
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
        const cfgBtn = findByObjectName(detail, "nightLightConfigureButton")

        // Initially Off: switch is visible and unchecked, intensity slider is hidden, configure button visible.
        compare(nlStatus.text, "Off")
        verify(nlSwitch.visible && !nlSwitch.checked)
        verify(!nlIntensity.visible)
        verify(cfgBtn.visible)

        // Turning Night Light on reveals the conditional intensity slider and hides Configure button.
        mouseClick(nlSwitch)
        compare(nl.enableCalls, 1)
        verify(nl.enabled)
        verify(nlSwitch.checked)
        compare(nlStatus.text, "4500 K")
        verify(nlIntensity.visible)
        verify(!cfgBtn.visible)
        compare(nlStrengthLabel.text, "36%")

        // Adjusting intensity previews and commits the new strength.
        nlSlider.value = 60
        nlSlider.moved()
        compare(nl.previewCalls, 1)
        compare(nl.lastPreviewStrength, 60)
        compare(nl.setStrengthCalls, 1)
        compare(nl.lastSetStrength, 60)
        compare(nlStrengthLabel.text, "60%")

        // If inhibited while enabled, slider hides and toggling switch resumes via setInhibited(false).
        nl.inhibited = true
        compare(nlStatus.text, "Paused")
        verify(!nlIntensity.visible)
        verify(!nlSwitch.checked)
        mouseClick(nlSwitch)
        compare(nl.inhibitCalls, 1)
        verify(!nl.inhibited)
        verify(nlIntensity.visible)

        // Turning Night Light off hides the intensity slider and restores Configure button.
        mouseClick(nlSwitch)
        compare(nl.enableCalls, 2)
        verify(!nl.enabled)
        verify(!nlIntensity.visible)
        verify(cfgBtn.visible)

        let backCount = 0
        let settingsCount = 0
        detail.backRequested.connect(() => { backCount++ })
        detail.settingsRequested.connect(() => { settingsCount++ })
        mouseClick(cfgBtn)
        compare(settingsCount, 1)
        mouseClick(findByObjectName(detail, "brightnessDetailBack"))
        compare(backCount, 1)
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
