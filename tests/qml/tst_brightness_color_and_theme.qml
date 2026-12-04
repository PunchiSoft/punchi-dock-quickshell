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
            property bool enabled: true
            property bool running: true
            property bool inhibited: false
            property int currentTemperature: 4500
            property int inhibitCalls: 0
            function setInhibited(v: bool): bool { inhibitCalls++; inhibited = v; return true }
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
        compare(nlStatus.text, "4500 K")

        const nlSwitch = findByObjectName(detail, "nightLightPauseSwitch")
        verify(nlSwitch.visible && nlSwitch.checked)
        mouseClick(nlSwitch)
        compare(nl.inhibitCalls, 1)
        compare(nlStatus.text, "Paused")

        nl.enabled = false
        const cfgBtn = findByObjectName(detail, "nightLightConfigureButton")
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
