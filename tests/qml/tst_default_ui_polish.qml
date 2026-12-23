// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../config"
import "../../modules/settings"
import "../../modules/topbar"

TestCase {
    id: test
    name: "PunchiDefaultUiPolish"
    when: windowShown
    visible: true
    width: 640
    height: 480

    Component {
        id: scaleFixture
        PunchiSettingsScaleControl {
            width: 360
            title: "Panel height"
            controlName: "testHeight"
            minimumText: "Minimum"
            nearMinimumText: "Recommended"
            nearMinimumPosition: 0.2
            maximumText: "Maximum"
            from: 36
            to: 96
            stepSize: 4
            value: 48
        }
    }

    Component {
        id: weatherFixture
        PunchiTopBarWeatherCard {
            width: 210
            plasmaWeatherAvailable: true
            kweatherAvailable: true
        }
    }

    Component {
        id: powerFixture
        PunchiTopBarPowerProfileCard {
            width: 240
            energy: QtObject {
                readonly property bool powerProfilesAvailable: true
                readonly property bool profilePending: false
                readonly property bool tlpInstalled: false
                readonly property string activeProfile: "balanced"
                readonly property string profileError: ""
                readonly property string performanceInhibitedReason: ""
                readonly property string performanceDegradedReason: ""
                readonly property var profiles: [
                    {id: "power-saver", label: "Power Save", known: true, inhibited: false},
                    {id: "balanced", label: "Balanced", known: true, inhibited: false},
                    {id: "performance", label: "Performance", known: true, inhibited: false}
                ]
                function setProfile(profileId) {}
            }
        }
    }

    Component {
        id: settingsFixture
        PunchiShellSettings {}
    }

    Component {
        id: menuSettingsFixture
        PunchiDockMenuSettings {
            width: 520
        }
    }

    function test_recommendedSliderMarkerVisibilityAndAlignment() {
        const control = createTemporaryObject(scaleFixture, test, {
            showNearMinimumMarker: true
        })
        verify(control !== null)
        waitForRendering(control)
        const minMarker = findChild(control, "testHeightMinimumMarker")
        const recMarker = findChild(control, "testHeightRecommendedMarker")
        const maxMarker = findChild(control, "testHeightMaximumMarker")
        verify(minMarker !== null && recMarker !== null && maxMarker !== null)
        compare(minMarker.visible, true)
        compare(recMarker.visible, true)
        compare(maxMarker.visible, true)
        compare(findChild(control, "testHeightNearMinimumLabel").text, "Recommended")
        const slider = findChild(control, "testHeight")
        verify(slider !== null)
        const expectedCenter = slider.leftPadding
            + (slider.handle ? slider.handle.width / 2 : 0)
            + Math.max(0, slider.availableWidth - (slider.handle ? slider.handle.width : 0)) * 0.2
        verify(Math.abs((recMarker.x + recMarker.width / 2) - expectedCenter) <= 1.5,
            "Marker center should match 0.2 track position")
        compare(recMarker.atRecommended, true)
        verify(recMarker.height >= 7)

        // Descriptive intermediate label ("Small") still gets a neutral tick.
        control.showNearMinimumMarker = false
        waitForRendering(control)
        compare(recMarker.visible, true)

        control.value = 72
        waitForRendering(control)
        compare(recMarker.atRecommended, false)
    }

    function test_unconfiguredWeatherButtonsNeverClip() {
        const card = createTemporaryObject(weatherFixture, test)
        verify(card !== null)
        waitForRendering(card)
        const configureBtn = findChild(card, "clockDashboardWeatherConfigure")
        const kdeBtn = findChild(card, "clockDashboardWeatherOpenKdeWidget")
        const kweatherBtn = findChild(card, "clockDashboardWeatherOpenKWeather")
        const regionalBtn = findChild(card, "clockDashboardWeatherRegionalButton")
        verify(configureBtn !== null && kdeBtn !== null && kweatherBtn !== null && regionalBtn !== null)
        const cfgRect = configureBtn.mapToItem(card, 0, 0, configureBtn.width, configureBtn.height)
        const kdeRect = kdeBtn.mapToItem(card, 0, 0, kdeBtn.width, kdeBtn.height)
        const regRect = regionalBtn.mapToItem(card, 0, 0, regionalBtn.width, regionalBtn.height)
        verify(cfgRect.x >= 0, "Configure button must not clip left: " + cfgRect.x)
        verify(cfgRect.x + cfgRect.width <= card.width + 0.5, "Configure button must fit inside card")
        verify(kdeRect.y >= cfgRect.y + cfgRect.height - 1, "Secondary row must sit below Configure")
        verify(regRect.x + regRect.width <= card.width + 0.5, "Regional button must fit inside card")
    }

    function test_powerProfileCompactIconsAndBalancedSymbolicIcon() {
        const card = createTemporaryObject(powerFixture, test, {
            compactIconsOnly: true
        })
        verify(card !== null)
        waitForRendering(card)
        compare(card.iconForProfile("balanced"), "battery-profile-balanced-symbolic")
        const headerLabel = findChild(card, "clockDashboardPowerHeaderLabel")
        compare(headerLabel.text, "Power profile · Balanced")
        const headerIcon = findChild(card, "clockDashboardPowerHeaderIcon")
        compare(headerIcon.fallback, "speedometer")
        compare(headerIcon.isMask, true)
        const balBtn = findChild(card, "clockDashboardPowerProfile-balanced")
        const balLabel = findChild(card, "clockDashboardPowerProfileLabel-balanced")
        const balIcon = findChild(card, "clockDashboardPowerProfileIcon-balanced")
        compare(balLabel.visible, false)
        compare(balIcon.fallback, "speedometer")
        compare(balIcon.isMask, true)
        compare(balBtn.Accessible.name, "Balanced")

        card.compactIconsOnly = false
        waitForRendering(card)
        compare(headerLabel.text, "Power profile")
        compare(balLabel.visible, true)
    }

    function test_dynamicFullscreenShortcutLabelPreservesPreference() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.menuShortcut = ""
        settings.menuIgnoreShortcutInFullscreen = true
        const page = createTemporaryObject(menuSettingsFixture, test, {
            settings: settings
        })
        try {
            verify(page !== null)
            waitForRendering(page)
            const toggle = findChild(page, "menuIgnoreShortcutInFullscreen")
            verify(toggle !== null)
            compare(toggle.enabled, false)
            compare(toggle.checked, true)
            compare(toggle.Accessible.name, "Disable menu shortcut in fullscreen apps (none set)")

            settings.menuShortcut = "Meta"
            compare(toggle.enabled, true)
            compare(toggle.checked, true)
            compare(toggle.Accessible.name, "Disable Meta in fullscreen apps")

            settings.menuShortcut = "Alt+Space"
            compare(toggle.Accessible.name, "Disable Alt+Space in fullscreen apps")
        } finally {
            // A12: destroy page before settings so bindings never read a null settings object.
            if (page && Qt.isQtObject(page)) {
                page.destroy()
                tryVerify(() => !Qt.isQtObject(page))
            }
        }
    }

    function test_powerProfileThumbFollowsButtonInLtrAndRtl() {
        for (const rtl of [false, true]) {
            const card = createTemporaryObject(powerFixture, test, {
                width: 240,
                reducedMotion: true,
                "LayoutMirroring.enabled": rtl,
                "LayoutMirroring.childrenInherit": true
            })
            verify(card !== null)
            waitForRendering(card)
            const shell = findChild(card, "clockDashboardPowerSelector")
            const thumb = findChild(card, "clockDashboardPowerThumb")
            const balBtn = findChild(card, "clockDashboardPowerProfile-balanced")
            verify(shell !== null && thumb !== null && balBtn !== null)
            const balOrigin = balBtn.mapToItem(shell, 0, 0)
            verify(Math.abs(thumb.x - balOrigin.x) <= 1,
                "RTL=" + rtl + " thumb.x=" + thumb.x + " expected=" + balOrigin.x)
            verify(Math.abs(thumb.width - balBtn.width) <= 1,
                "RTL=" + rtl + " thumb.width=" + thumb.width + " expected=" + balBtn.width)
        }
    }

    function test_powerProfileCompactHeaderPrioritizesActiveName() {
        for (const widthValue of [240, 360]) {
            const card = createTemporaryObject(powerFixture, test, {
                width: widthValue,
                compactIconsOnly: true,
                shortcutText: "Meta+B"
            })
            verify(card !== null)
            waitForRendering(card)
            const headerLabel = findChild(card, "clockDashboardPowerHeaderLabel")
            verify(headerLabel !== null)
            verify(headerLabel.text.indexOf("Balanced") >= 0,
                "Width " + widthValue + " dropped active name: " + headerLabel.text)
            compare(headerLabel.Accessible.name, "Power profile: Balanced")
            if (widthValue === 240) {
                verify(!headerLabel.truncated,
                    "Compact 240px header truncated active profile name: " + headerLabel.text)
            }
        }
    }

    function test_scaleControlCaptionsNeverOverlapInLtrAndRtl() {
        const cases = [
            {min: "Translucent", mid: "Recommended", max: "Solid", pos: 0.25},
            {min: "0 px", mid: "Recommended", max: "48 px", pos: 4/48},
            {min: "Minimum", mid: "Recommended", max: "Maximum", pos: 0.2}
        ]
        for (const c of cases) {
            for (const rtl of [false, true]) {
                for (const w of [240, 320, 360, 520]) {
                    const control = createTemporaryObject(scaleFixture, test, {
                        width: w,
                        minimumText: c.min,
                        nearMinimumText: c.mid,
                        maximumText: c.max,
                        nearMinimumPosition: c.pos,
                        "LayoutMirroring.enabled": rtl,
                        "LayoutMirroring.childrenInherit": true
                    })
                    verify(control !== null)
                    waitForRendering(control)
                    const captions = findChild(control, "testHeightCaptions")
                    const minLbl = findChild(control, "testHeightMinimumLabel")
                    const midLbl = findChild(control, "testHeightNearMinimumLabel")
                    const maxLbl = findChild(control, "testHeightMaximumLabel")
                    verify(captions !== null && minLbl !== null && midLbl !== null && maxLbl !== null)
                    const labels = [minLbl, midLbl, maxLbl]
                    for (let i = 0; i < labels.length; ++i) {
                        const a = labels[i]
                        verify(a.x >= -0.5 && a.x + a.width <= captions.width + 0.5,
                            "Caption out of bounds (rtl=" + rtl + ", w=" + w + ", " + a.text + ")")
                        for (let j = i + 1; j < labels.length; ++j) {
                            const b = labels[j]
                            const overlapX = a.x < b.x + b.width - 0.5 && b.x < a.x + a.width - 0.5
                            const overlapY = a.y < b.y + b.height - 0.5 && b.y < a.y + a.height - 0.5
                            verify(!(overlapX && overlapY),
                                "Captions overlapped (rtl=" + rtl + ", w=" + w + "): "
                                + a.text + " [" + a.x + "," + (a.x + a.width) + "] vs "
                                + b.text + " [" + b.x + "," + (b.x + b.width) + "]")
                        }
                    }
                }
            }
        }
    }

    Component {
        id: popupIconFixture
        PunchiSettingsIconSizeControl {
            width: 360
            title: "Grid"
            controlName: "popupIconSize"
            from: 24
            to: 96
            recommendedValue: 48
            value: 48
        }
    }

    function test_popupIconSizeSliderSharesRecommendedMarkers() {
        const control = createTemporaryObject(popupIconFixture, test)
        verify(control !== null)
        waitForRendering(control)
        const minMarker = findChild(control, "popupIconSizeMinimumMarker")
        const recMarker = findChild(control, "popupIconSizeRecommendedMarker")
        const maxMarker = findChild(control, "popupIconSizeMaximumMarker")
        const recLabel = findChild(control, "popupIconSizeNearMinimumLabel")
        verify(minMarker !== null && recMarker !== null && maxMarker !== null && recLabel !== null)
        verify(minMarker.visible && recMarker.visible && maxMarker.visible && recLabel.visible)
        compare(recLabel.text, "Recommended")
        compare(recMarker.atRecommended, true)
        control.value = 64
        waitForRendering(control)
        compare(recMarker.atRecommended, false)
    }

    Component {
        id: dndControlFixture
        PunchiTopBarDoNotDisturbControl {
            width: 300
        }
    }

    function test_dndWarningBannerActionsWhenServiceAbsent() {
        const absentControl = createTemporaryObject(dndControlFixture, test, {
            control: {
                active: false,
                manualActive: false,
                canToggle: true,
                ownerState: "absent",
                absenceSettled: true,
                statusText: "Unavailable",
                setManualEnabled: function(value) {}
            }
        })
        verify(absentControl !== null)
        waitForRendering(absentControl)
        const banner = findChild(absentControl, "topBarDoNotDisturbUnavailableBanner")
        verify(banner !== null && banner.visible)
        const enableSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "enableFallbackRequested" }', test)
        enableSpy.target = absentControl
        const kdeSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "settingsRequested" }', test)
        kdeSpy.target = absentControl

        const enableBtn = findChild(absentControl, "topBarDoNotDisturbEnableFallback")
        const kdeBtn = findChild(absentControl, "topBarDoNotDisturbKdeSettings")
        compare(enableBtn.text, "Turn on here")
        compare(kdeBtn.text, "KDE settings")
        enableBtn.clicked()
        compare(enableSpy.count, 1)
        kdeBtn.clicked()
        compare(kdeSpy.count, 1)

        // Hidden when a notification service owner is present.
        const presentControl = createTemporaryObject(dndControlFixture, test, {
            control: {
                active: false,
                manualActive: false,
                canToggle: true,
                ownerState: "present",
                absenceSettled: false,
                statusText: "Off",
                setManualEnabled: function(value) {}
            }
        })
        compare(findChild(presentControl, "topBarDoNotDisturbUnavailableBanner").visible, false)
    }
}
