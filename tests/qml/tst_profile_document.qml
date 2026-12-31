// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile
import "../../config/PunchiProfileDocument.js" as PunchiProfileDocument
import "../../config/PunchiTrayItems.js" as PunchiTrayItems

TestCase {
    name: "PunchiProfileDocument"

    function test_utf8_byte_length_counts_encoded_bytes() {
        compare(PunchiProfileDocument.utf8ByteLength(""), 0)
        compare(PunchiProfileDocument.utf8ByteLength("abc"), 3)
        compare(PunchiProfileDocument.utf8ByteLength("é"), 2)
        compare(PunchiProfileDocument.utf8ByteLength("漢"), 3)
        compare(PunchiProfileDocument.utf8ByteLength("😀"), 4)
        compare(PunchiProfileDocument.utf8ByteLength("aé漢😀"), 10)
        compare(PunchiProfileDocument.utf8ByteLength("漢".repeat(10)), 30)
        const ascii = "x".repeat(1024)
        compare(PunchiProfileDocument.utf8ByteLength(ascii), ascii.length)
    }

    function test_keepOpenRejectsNonBooleanValues() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            controlCenterKeepOpen: "true"})).reason, "invalid-field")
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            controlCenterKeepOpen: true})).ok)
    }

    function test_languageModeValidation() {
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "auto"})).ok)
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "en"})).ok)
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "es"})).ok)
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "pt_BR"})).ok)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "../es"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: "es_cl"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            languageMode: 42})).reason, "invalid-field")
    }

    function test_trayItemModesValidation() {
        verify(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarTrayItemModes: { "steam": "hidden", "org.kde.discovernotifier": "shown", "telegram": "auto" }
        })).ok)
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, topBarTrayItemModes: "hidden"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, topBarTrayItemModes: { "steam": "disabled" }
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, topBarTrayItemModes: { "Steam": "hidden" }
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, topBarTrayItemModes: { "bad\nkey": "hidden" }
        })).reason, "invalid-field")
        const oversized = {}
        for (let i = 0; i < 129; ++i) oversized["app" + i] = "hidden"
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, topBarTrayItemModes: oversized
        })).reason, "invalid-field")

        // Generic Chromium/Electron and AppIndicator SNI IDs derive a stable key
        // from the application title instead of a launch-order numeric suffix.
        compare(PunchiTrayItems.normalizeKey("chrome_status_icon_1", "ChatGPT"), "chatgpt")
        compare(PunchiTrayItems.normalizeKey("chrome_status_icon_2", ":1.142", "Discord"), "discord")
        compare(PunchiTrayItems.normalizeKey("appindicator1", "Slack"), "slack")
        compare(PunchiTrayItems.normalizeKey("chrome_status_icon_1", ""), "chrome_status_icon_1")
        compare(PunchiTrayItems.normalizeKey("Notificador de Discover_org.kde.DiscoverNotifier", "Actualizaciones"),
            "org.kde.discovernotifier")
        compare(PunchiTrayItems.normalizeKey("Steam", "Steam"), "steam")
    }

    function test_first_run_profile_is_a_valid_document() {
        const defaults = PunchiDefaultProfile.fresh()
        compare(defaults.version, 24)
        const parsed = PunchiProfileDocument.parse(PunchiProfileDocument.serialize(defaults))
        verify(parsed.ok)
        compare(parsed.profile.version, 24)
        compare(parsed.profile.pinnedIds.length, defaults.pinnedIds.length)
        compare(parsed.profile.containers.length, defaults.containers.length)
        compare(parsed.profile.topBarEnabled, false)
        compare(parsed.profile.menuPresentation, "normal")
        compare(parsed.profile.menuShowSessionControls, true)
        compare(parsed.profile.controlCenterMode, "auto")
        compare(parsed.profile.controlCenterCustom, false)
        compare(parsed.profile.controlCenterScale, 100)
        compare(parsed.profile.topBarClockTimeFormat, "system")
        compare(parsed.profile.topBarClockDateFormat, "system")
        compare(parsed.profile.topBarClockAlignment, "center")
        compare(parsed.profile.topBarClockPopupMode, "balloon")
        compare(parsed.profile.topBarClockShowCpuPill, true)
        compare(parsed.profile.topBarClockShowMediaPill, true)
        compare(parsed.profile.topBarClockMediaSpectrumMulticolor, true)
        compare(parsed.profile.topBarThirdPartyTrayEnabled, true)
        compare(parsed.profile.topBarMenuButtonIcon, "start-here-kde")
        compare(parsed.profile.topBarMenuButtonShowText, true)
        compare(parsed.profile.topBarMenuButtonText, "")
        compare(parsed.profile.windowPreviewGeometry, "both")
    }

    function test_fresh_profile_is_independent() {
        const first = PunchiDefaultProfile.fresh()
        first.pinnedIds.push("desktop:example.desktop")
        first.containers[0].title = "changed"
        const second = PunchiDefaultProfile.fresh()
        verify(second.pinnedIds.indexOf("desktop:example.desktop") < 0)
        compare(second.containers[0].title, "Downloads")
    }

    function test_raw_saved_profile_is_accepted() {
        const raw = JSON.stringify({version: 11, dockEdge: "left", sizePercent: 125})
        const parsed = PunchiProfileDocument.parse(raw)
        verify(parsed.ok)
        compare(parsed.profile.dockEdge, "left")
        compare(parsed.profile.sizePercent, 125)
    }

    function test_roundtrip_preserves_a_complete_profile() {
        const profile = PunchiDefaultProfile.fresh()
        profile.dockEdge = "right"
        profile.panelMode = "autohide"
        profile.pinnedIds = ["files", "browser", "item:trash"]
        profile.containers = [{
            id: "downloads", path: "", title: "Downloads", icon: "folder-downloads",
            layout: "list", sortMode: "size", browseSubfolders: false, hiddenEntries: ["a.txt"]
        }]
        const parsed = PunchiProfileDocument.parse(PunchiProfileDocument.serialize(profile))
        verify(parsed.ok)
        verify(JSON.stringify(parsed.profile) === JSON.stringify(profile))
    }

    function test_rejects_malformed_documents() {
        compare(PunchiProfileDocument.parse("").reason, "invalid-json")
        compare(PunchiProfileDocument.parse("{").reason, "invalid-json")
        compare(PunchiProfileDocument.parse("[]").reason, "not-profile")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 0})).reason, "not-profile")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 25})).reason, "newer")
        compare(PunchiProfileDocument.parse(JSON.stringify({schema: "other", version: 1,
            profile: {version: 11}})).reason, "not-profile")
        compare(PunchiProfileDocument.parse(JSON.stringify({schema: "punchi-dock-quickshell/profile",
            version: 2, profile: {version: 11}})).reason, "newer")
        compare(PunchiProfileDocument.parse(JSON.stringify({schema: "punchi-dock-quickshell/profile",
            version: 1, profile: {version: 25}})).reason, "newer")
         compare(PunchiProfileDocument.parse(" ".repeat(PunchiProfileDocument.maximumBytes + 1)).reason,
            "too-large")
    }

    function test_rejects_invalid_fields() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            pinnedIds: ["files", "files"]})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            pinnedIds: ["../outside"]})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11, sizePercent: 10})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11, popupScale: 2})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11, dockEdge: "top"})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            edgeMargin: 49})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            edgeMargin: -1})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            edgeMargin: 1.5})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            panelMode: "unknown"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            containers: [{id: "downloads", path: "relative", title: "Downloads",
                icon: "folder-downloads"}]})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            containers: [{id: "downloads", path: "", title: "Downloads",
                icon: "folder-downloads", hiddenEntries: ["../escape"]}]})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            iconOverrides: {"files": "../escape"}})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 11,
            recentApplicationsCount: true})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 13,
            recentApplicationsPresentation: "window"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 13,
            recentApplicationsContainerLayout: "carousel"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuShortcut: 5})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuShortcut: "Ctrl+\nM"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterMode: "custom"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterMode: "huge"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterCustom: 1})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterScale: 74})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterScale: 151})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: 5})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "x".repeat(257)})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "bad\nicon"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "https://example.invalid/icon.png"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "file:///etc/passwd"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "../escape"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonShowText: 1})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonText: "x".repeat(129)})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonText: "bad\ntext"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            windowMinimizeReaction: "swing"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            windowMinimizeReaction: 5})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17, containers: [
            {id: "folder-1", path: "/tmp/a\nb", title: "A", icon: "folder"}]})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17, containers: [
            {id: "folder-1", path: "/tmp", title: "A", icon: "https://example.invalid/x.png"}]})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17, containers: [
            {id: "folder-1", path: "/tmp/a", title: "x".repeat(129), icon: "folder"}]})).reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17, containers: [
            {id: "folder-1", path: "/tmp/a", title: "A", icon: "x".repeat(257)}]})).reason,
            "invalid-field")
    }

    function test_controlCentreVisibilityRejectsMalformedModes() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 20,
            controlCenterItemModes: {wifi: "shown", media: "disabled"},
            controlCenterShowAll: true})).ok, true)
        for (const modes of [{unknown: "shown"}, {wifi: "hidden"}, [], null]) {
            compare(PunchiProfileDocument.parse(JSON.stringify({version: 20,
                controlCenterItemModes: modes})).reason, "invalid-field")
        }
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 20,
            controlCenterShowAll: "true"})).reason, "invalid-field")
    }

    function test_accepts_clock_presets() {
        const valid = PunchiProfileDocument.parse(JSON.stringify({version: 19,
            topBarClockTimeFormat: "24h-seconds", topBarClockDateFormat: "named-long"}))
        verify(valid.ok)
        compare(valid.profile.topBarClockTimeFormat, "24h-seconds")
        compare(valid.profile.topBarClockDateFormat, "named-long")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 19,
            topBarClockTimeFormat: "24h", topBarClockDateFormat: "hidden"})).ok, true)
        // An older profile without the fields is valid and keeps the defaults
        // in the settings restore path.
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 19,
            topBarClockTimeFormat: "12h"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 19,
            topBarClockDateFormat: "numeric"})).reason, "invalid-field")
    }

    function test_accepts_menu_presentation() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18,
            menuPresentation: "compact"})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 14,
            menuPresentation: "compact"})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18,
            menuPresentation: "unknown"})).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18,
            menuPresentation: 1})).reason, "invalid-field")
    }

    function test_accepts_menu_show_session_controls() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            menuShowSessionControls: false})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            menuShowSessionControls: "no"})).reason, "invalid-field")
    }

    function test_accepts_menu_hover_hop() {
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18,
            menuHoverAnimation: "hop"})).ok, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 18,
            menuHoverAnimation: "jump"})).reason, "invalid-field")
    }

    function test_accepts_menu_button_fields() {
        const explicit = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonIcon: "folder", topBarMenuButtonShowText: false,
            topBarMenuButtonText: "Inicio"}))
        verify(explicit.ok)
        compare(explicit.profile.topBarMenuButtonIcon, "folder")
        compare(explicit.profile.topBarMenuButtonShowText, false)
        compare(explicit.profile.topBarMenuButtonText, "Inicio")
        const empty = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarMenuButtonText: "   "}))
        verify(empty.ok)
        compare(empty.profile.topBarMenuButtonText, "   ")
    }
    function test_accepts_control_center_fields_and_legacy_scale() {
        const explicit = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterMode: "large", controlCenterCustom: true,
            controlCenterScale: 150}))
        verify(explicit.ok)
        compare(explicit.profile.controlCenterMode, "large")
        compare(explicit.profile.controlCenterCustom, true)
        compare(explicit.profile.controlCenterScale, 150)
        // The first control-centre field was only the numeric percentage; it
        // remains a valid document and is migrated by the settings restore.
        const legacy = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            controlCenterScale: 100}))
        verify(legacy.ok)
        compare(legacy.profile.controlCenterScale, 100)
        compare(legacy.profile.controlCenterMode, undefined)
    }
    function test_accepts_menuShortcut() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuShortcut: "Ctrl+Alt+M"}))
        verify(parsed.ok)
        compare(parsed.profile.menuShortcut, "Ctrl+Alt+M")
    }

    function test_accepts_menuIgnoreShortcutInFullscreenBoolean() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 24,
            menuIgnoreShortcutInFullscreen: true}))
        verify(parsed.ok)
        compare(parsed.profile.menuIgnoreShortcutInFullscreen, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            menuIgnoreShortcutInFullscreen: "yes"})).reason, "invalid-field")
    }

    function test_accepts_menuTextShadowBoolean() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuTextShadow: true}))
        verify(parsed.ok)
        compare(parsed.profile.menuTextShadow, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuTextShadow: "on"})).reason, "invalid-field")
    }

    function test_accepts_hiddenMenuButton() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuShowDockButton: false}))
        verify(parsed.ok)
        compare(parsed.profile.menuShowDockButton, false)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuShowDockButton: "no"})).reason, "invalid-field")
    }

    function test_accepts_hiddenCloseButton() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuCloseButtonPosition: "hidden"}))
        verify(parsed.ok)
        compare(parsed.profile.menuCloseButtonPosition, "hidden")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 16,
            menuCloseButtonPosition: "center"})).reason, "invalid-field")
    }

    function test_accepts_recentApplicationPresentation() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 13,
            recentApplicationsPresentation: "icons", recentApplicationsContainerLayout: "fan"}))
        verify(parsed.ok)
        compare(parsed.profile.recentApplicationsPresentation, "icons")
        compare(parsed.profile.recentApplicationsContainerLayout, "fan")
    }

    function test_accepts_topPanelBoolean() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarEnabled: true}))
        verify(parsed.ok)
        compare(parsed.profile.topBarEnabled, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            topBarEnabled: "on"})).reason, "invalid-field")
        // The field is optional so a profile written before it stays valid.
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 16})).ok)
    }

    function test_batteryPercentagePreferenceIsOptionalAndBoolean() {
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 24})).ok)
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 24,
            topBarShowBatteryPercentage: true}))
        verify(parsed.ok)
        compare(parsed.profile.topBarShowBatteryPercentage, true)
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 24,
            topBarShowBatteryPercentage: "yes"})).reason, "invalid-field")
    }

    function test_accepts_windowPreviewGeometry() {
        const parsed = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            windowPreviewGeometry: "width"}))
        verify(parsed.ok)
        compare(parsed.profile.windowPreviewGeometry, "width")
        const parsedOff = PunchiProfileDocument.parse(JSON.stringify({version: 17,
            windowPreviewGeometry: "off"}))
        verify(parsedOff.ok)
        compare(parsedOff.profile.windowPreviewGeometry, "off")
        compare(PunchiProfileDocument.parse(JSON.stringify({version: 17,
            windowPreviewGeometry: "diagonal"})).reason, "invalid-field")
        // The field is optional so a profile written before it stays valid.
        verify(PunchiProfileDocument.parse(JSON.stringify({version: 16})).ok)
    }

    function test_rejects_prototype_keys() {
        compare(PunchiProfileDocument.parse('{"version":11,"__proto__":{"polluted":true}}').reason,
            "invalid-field")
        compare(PunchiProfileDocument.parse('{"version":11,"constructor":{"prototype":{}}}').reason,
            "invalid-field")
    }

    function test_validates_weatherSettings() {
        const valid = PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarClockShowWeatherPill: true,
            topBarClockMediaArtworkStyle: "cassette",
            topBarWeatherUnit: "celsius",
            topBarPowerProfileColorEnabled: true,
            topBarPowerSaverColor: "blue",
            topBarBalancedColor: "normal",
            topBarPerformanceColor: "red",
            topBarWeatherLocation: {
                configured: true,
                name: "Los Ángeles",
                admin1: "Biobío",
                country: "Chile",
                displayName: "Los Ángeles, Biobío",
                latitude: -37.4697,
                longitude: -72.3537
            }
        }))
        verify(valid.ok)
        compare(valid.profile.topBarWeatherUnit, "celsius")
        compare(valid.profile.topBarClockMediaArtworkStyle, "cassette")
        compare(valid.profile.topBarPerformanceColor, "red")
        const customHex = PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarPowerSaverColor: "#1A2b3C",
            topBarBalancedColor: "#00ff88",
            topBarPerformanceColor: "#ff3355"
        }))
        verify(customHex.ok)
        compare(customHex.profile.topBarPowerSaverColor, "#1A2b3C")
        compare(customHex.profile.topBarBalancedColor, "#00ff88")
        compare(customHex.profile.topBarPerformanceColor, "#ff3355")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarPowerSaverColor: "#fff"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarPowerSaverColor: "#11223344"
        })).reason, "invalid-field")
        const brightnessOsd = PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarBrightnessOsdVisible: false
        }))
        verify(brightnessOsd.ok)
        compare(brightnessOsd.profile.topBarBrightnessOsdVisible, false)
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarBrightnessOsdVisible: "no"
        })).reason, "invalid-field")
        const holidayCfg = PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarCalendarHolidaysEnabled: false,
            topBarCalendarHolidayRegion: "cl_es"
        }))
        verify(holidayCfg.ok)
        compare(holidayCfg.profile.topBarCalendarHolidaysEnabled, false)
        compare(holidayCfg.profile.topBarCalendarHolidayRegion, "cl_es")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarCalendarHolidaysEnabled: "yes"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarCalendarHolidayRegion: "../bad"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarClockMediaArtworkStyle: "vinyl"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarWeatherUnit: "kelvin"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarPerformanceColor: "purple"
        })).reason, "invalid-field")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarWeatherLocation: {
                configured: true,
                name: "Bad",
                latitude: 95,
                longitude: 0
            }
        })).reason, "invalid-field")
    }

    function test_validates_controlCenterQuickAppsAndFloatingAttach() {
        const valid = PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarFloatingAttachOnContact: false,
            controlCenterPinnedApps: ["org.kde.konsole.desktop", "org.kde.dolphin.desktop"]
        }))
        verify(valid.ok)
        compare(valid.profile.topBarFloatingAttachOnContact, false)
        compare(valid.profile.controlCenterPinnedApps, ["org.kde.konsole.desktop", "org.kde.dolphin.desktop"])

        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            topBarFloatingAttachOnContact: "yes"
        })).reason, "invalid-field")

        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            controlCenterPinnedApps: "org.kde.konsole.desktop"
        })).reason, "invalid-field")

        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            controlCenterPinnedApps: ["../evil.desktop"]
        })).reason, "invalid-field")

        const eleven = []
        for (let i = 0; i < 11; ++i) eleven.push("app-" + i + ".desktop")
        compare(PunchiProfileDocument.parse(JSON.stringify({
            version: 24,
            controlCenterPinnedApps: eleven
        })).reason, "invalid-field")
    }
    function test_fanShapeFields(): void {
        const parse = fields => PunchiProfileDocument.parse(JSON.stringify(
            Object.assign({version: 24}, fields)))
        verify(parse({popupFanRowLimit: 12, popupFanRowAngle: -3, popupFanSpeedPercent: 200}).ok)
        for (const fields of [{popupFanRowLimit: 2}, {popupFanRowLimit: 4.5},
                {popupFanRowAngle: 3.1}, {popupFanRowAngle: -3.1}, {popupFanRowAngle: "1"},
                {popupFanSpeedPercent: 0}, {popupFanSpeedPercent: 201}])
            verify(!parse(fields).ok, JSON.stringify(fields))
    }
    function test_validates_containerIconsStrictlyOnImport(): void {
        const baseContainer = icon => ({
            id: "docs", path: "/tmp", title: "Docs", icon: icon, layout: "grid"
        })
        verify(PunchiProfileDocument.parse(JSON.stringify({
            version: 24, containers: [baseContainer("folder-documents")]
        })).ok)
        for (const badIcon of ["/tmp/custom.png", "https://example.com/a.png", "file:///tmp/a.png", "../evil"]) {
            compare(PunchiProfileDocument.parse(JSON.stringify({
                version: 24, containers: [baseContainer(badIcon)]
            })).reason, "invalid-field", badIcon)
        }
    }
}
