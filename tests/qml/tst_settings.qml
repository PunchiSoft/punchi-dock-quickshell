// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../../config"
import "../../services"
import "../../modules/settings"
TestCase {
    id: test
    name: "DockSettings"
    when: windowShown
    width: 600
    height: 900
    Component { id: fixture; PunchiSettingsView { settings: PunchiShellSettings {} } }
    Component { id: settingsFixture; PunchiShellSettings {} }
    Component {
        id: placementFixture
        PunchiSettingsView {
            settings: PunchiShellSettings {}
            screens: [{name: "DP-1", model: "Test panel"}]
            primaryScreenName: "DP-1"
            runningApplications: QtObject {
                property bool available: true
                property var virtualDesktops: [{id: 1, name: "One", current: true},
                    {id: 2, name: "Two", current: false}]
                property var activities: [{id: "work", name: "Work", current: true}]
            }
        }
    }
    Component { id: modelFixture; PunchiPinnedApplications { catalog: PunchiDockFixtureModel {}
        pinnedIds: [] } }
    // Double for the injected native KWin action owner. The view must only read
    // available and call open(); it never owns the action itself.
    Component {
        id: tilingEditorFixture
        QtObject {
            property bool available: true
            property string shortcutText: "Meta+T"
            property int revisions: 0
            property int opens: 0
            function refresh(): void { revisions += 1 }
            function open(): bool { opens += 1; return true }
        }
    }
    function test_reactive_controls_and_reset() {
        const view = createTemporaryObject(fixture, test)
        const settings = view.settings
        settings.panelMode = "desktop"
        compare(findChild(view, "visibilityMode").currentIndex, 2)
        const zoom = findChild(view, "zoomScale")
        zoom.forceActiveFocus()
        keyClick(Qt.Key_Home)
        compare(settings.magnificationEnabled, false)
        compare(zoom.value, 100)
        verify(zoom.enabled)
        settings.sizePercent = 150
        compare(settings.iconSize, Math.round(settings.metrics.iconSize * 1.5))
        settings.bounceEnabled = false
        compare(settings.clickDuration, 0)
        settings.reset()
        compare(settings.sizePercent, 100)
        compare(settings.magnificationEnabled, true)
        compare(settings.panelMode, "reserve")
    }
    function test_windowsTilingEditorButton() {
        const view = createTemporaryObject(fixture, test)
        const editor = createTemporaryObject(tilingEditorFixture, test)
        view.tilingEditor = editor
        view.currentPage = 7
        const category = findChild(view, "windowsSettingsPage")
        const page = findChild(view, "settingsDockWindows")
        const button = findChild(view, "openTilingEditor")
        verify(category !== null && page !== null && button !== null)
        compare(category.text, "Windows")
        // Assigning the injected owner refreshes the native availability probe.
        verify(editor.revisions >= 1)
        compare(button.text, "Edit tiling layout")
        compare(button.Accessible.name, "Edit tiling layout")
        verify(button.enabled)
        // The page explains what the native editor can do, not only how to open it.
        const note = findChild(page, "tilingEditorNote")
        verify(note !== null)
        compare(note.text, "Opens KWin's native tiling editor, where you can split, move or remove custom tiles and choose the direction and place of each one. KWin saves the layout. To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.")
        const shortcut = findChild(page, "tilingEditorShortcut")
        verify(shortcut !== null)
        compare(shortcut.shortcutTokens.map(token => token.label), ["Meta", "T"])
        compare(button.Accessible.description, "Meta + T")
        editor.shortcutText = "Super+T"
        compare(shortcut.shortcutTokens.map(token => token.label), ["Meta", "T"])
        editor.shortcutText = "Ctrl+Alt+Y"
        compare(shortcut.shortcutTokens.map(token => token.label), ["Ctrl", "Alt", "Y"])
        editor.shortcutText = ""
        compare(shortcut.shortcutTokens.length, 0)
        compare(button.Accessible.description, "")
        verify(button.enabled)
        // The view fixture is not a shown window, so activation is exercised
        // through the control's signal; the window test below covers real
        // pointer and keyboard delivery.
        button.clicked()
        compare(editor.opens, 1)
        // An unavailable action, or none injected at all, disables the button.
        editor.available = false
        verify(!button.enabled)
        view.tilingEditor = null
        verify(!button.enabled)
    }
    function test_windowsCategoryNavigation() {
        const view = createTemporaryObject(fixture, test)
        const category = findChild(view, "windowsSettingsPage")
        verify(category !== null)
        compare(category.text, "Windows")
        category.clicked()
        compare(view.currentPage, 7)
        verify(findChild(view, "settingsDockWindows") !== null)
    }

    function test_windowPreviewGeometryIsLiveAndStored() {
        const view = createTemporaryObject(fixture, test)
        const settings = view.settings
        compare(settings.windowPreviewGeometry, "both")
        const combo = findChild(view, "windowPreviewGeometry")
        verify(combo !== null)
        compare(combo.currentIndex, 0)
        combo.currentIndex = 1
        combo.activated(1)
        compare(settings.windowPreviewGeometry, "width")
        compare(JSON.parse(JSON.stringify(settings.snapshot())).windowPreviewGeometry, "width")
        combo.currentIndex = 2
        combo.activated(2)
        compare(settings.windowPreviewGeometry, "off")
        compare(JSON.parse(JSON.stringify(settings.snapshot())).windowPreviewGeometry, "off")
        // A fresh object models the load path: an older profile has no field and
        // keeps the first-run default instead of inheriting a previous value.
        const older = createTemporaryObject(settingsFixture, test)
        older.restore({version: 16})
        compare(older.windowPreviewGeometry, "both")
        const explicit = createTemporaryObject(settingsFixture, test)
        explicit.restore({version: 17, windowPreviewGeometry: "width"})
        compare(explicit.windowPreviewGeometry, "width")
        explicit.restore({version: 17, windowPreviewGeometry: "off"})
        compare(explicit.windowPreviewGeometry, "off")
        explicit.restore({version: 17, windowPreviewGeometry: "invalid"})
        compare(explicit.windowPreviewGeometry, "both")
    }

    function test_persistent_pins_reorder_and_filter() {
        const view = createTemporaryObject(fixture, test)
        const model = createTemporaryObject(modelFixture, test)
        model.pinnedIds = Qt.binding(() => view.settings.pinnedIds)
        compare(model.count, 8)
        view.settings.pinnedIds = ["files", "browser", "kate", "systemsettings", "discover", "gwenview", "okular"]
        compare(model.count, 7)
        compare(model.get(1).appId, "browser")
        view.settings.pinnedIds = view.settings.pinnedIds.concat(["terminal"])
        compare(model.get(7).appId, "terminal")
        view.settings.pinnedIds = ["files", "browser", "kate", "systemsettings", "discover", "gwenview", "terminal", "okular"]
        compare(model.get(6).appId, "terminal")
        view.settings.pinnedIds = ["okular", "files"]
        compare(model.count, 2)
        compare(model.get(0).desktopId, "org.kde.okular")
        view.settings.pinnedIds = []
        compare(model.count, 0)
    }
    function test_invalid_persistence_and_roundtrip() {
        const view = createTemporaryObject(fixture, test)
        const settings = view.settings
        compare(settings.restore({version: 999}), false)
        settings.restore({version: 1, panelMode: "dodge", sizePercent: -1,
            maximumIconScale: 99, bounceEnabled: "false", pinnedIds: ["files", "files"]})
        compare(settings.panelMode, "reserve")
        compare(settings.sizePercent, 100)
        compare(settings.maximumIconScale, 2)
        compare(settings.bounceEnabled, true)
        compare(settings.pinnedIds.length, 11)
        compare(settings.pinnedIds[2], "item:folder:home")
        compare(settings.pinnedIds[9], "item:downloads")
        compare(settings.pinnedIds[10], "item:trash")
        compare(settings.recentApplicationsEnabled, true)
        compare(settings.recentApplicationsCount, 5)
        compare(settings.updateBadgeEnabled, true)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        data.pinnedIds = ["terminal"]
        data.reducedMotion = true
        data.panelMode = "desktop"
        data.recentApplicationsEnabled = false
        data.recentApplicationsCount = 8
        data.updateBadgeEnabled = false
        compare(settings.restore(data), true)
        compare(settings.effectiveReducedMotion, true)
        compare(settings.pinnedIds[0], "terminal")
        compare(settings.panelMode, "dodge-windows")
        compare(settings.recentApplicationsEnabled, false)
        compare(settings.recentApplicationsCount, 8)
        compare(settings.updateBadgeEnabled, false)
    }
    function test_menuOrderAndScrollBarMigrateFromPaging() {
        const settings = createTemporaryObject(settingsFixture, test)
        // The listing is alphabetical and scrolls continuously by default; the
        // visible bar starts off so the surface keeps its clean look.
        compare(settings.menuApplicationOrder, "alphabetical")
        compare(settings.menuShowScrollBar, false)
        // A version 15 profile stored the paging arrows; the same choice now
        // controls the scroll bar, including an explicitly disabled one.
        verify(settings.restore({version: 15, menuShowPageArrows: false}))
        compare(settings.menuShowScrollBar, false)
        verify(settings.restore({version: 15, menuShowPageArrows: true}))
        compare(settings.menuShowScrollBar, true)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.menuApplicationOrder, "alphabetical")
        compare(data.menuShowScrollBar, true)
        verify(settings.restore({version: 16, menuApplicationOrder: "categories",
            menuShowScrollBar: false}))
        compare(settings.menuApplicationOrder, "categories")
        compare(settings.menuShowScrollBar, false)
        // An unknown order keeps the previous value instead of splitting the
        // listing into a group the menu cannot name.
        verify(settings.restore({version: 16, menuApplicationOrder: "unsorted"}))
        compare(settings.menuApplicationOrder, "categories")
    }
    function test_menuShortcutPersistenceAndValidation() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.menuShortcut, "")
        settings.menuShortcut = "Ctrl+Alt+M"
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuShortcut, "Ctrl+Alt+M")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.menuShortcut, "Ctrl+Alt+M")
        // Invalid imported shortcuts leave the current value intact instead of
        // registering a control sequence.
        verify(restored.restore({version: 16, menuShortcut: "Ctrl+\nM"}))
        compare(restored.menuShortcut, "Ctrl+Alt+M")
        // An overlong value is rejected by the property guard.
        restored.menuShortcut = "x".repeat(257)
        compare(restored.menuShortcut, "")
    }
    function test_controlCentreKeepOpenPersistsAndDefaultsOff() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.controlCenterKeepOpen, false)
        settings.controlCenterKeepOpen = true
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(settings.snapshot()))
        compare(restored.controlCenterKeepOpen, true)
        verify(restored.restore({version: 22, controlCenterLayout: "split"}))
        compare(restored.controlCenterKeepOpen, false)
        compare(restored.controlCenterLayout, "split")
    }

    function test_controlCentreDesignPersistsAndOlderProfilesUseCompact() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.controlCenterLayout = "split"
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(settings.snapshot()))
        compare(restored.controlCenterLayout, "split")
        verify(restored.restore({version: 20}))
        compare(restored.controlCenterLayout, "compact")
        restored.controlCenterLayout = "unknown"
        compare(restored.controlCenterLayout, "compact")
    }

    function test_controlCentreModesPersistAndOlderProfilesUseAutomatic() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.controlCenterItemModes = {wifi: "disabled", media: "shown"}
        settings.controlCenterShowAll = true
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(settings.snapshot()))
        compare(restored.controlCenterItemModes.wifi, "disabled")
        compare(restored.controlCenterItemModes.media, "shown")
        compare(restored.controlCenterShowAll, true)
        verify(restored.restore({version: 19}))
        compare(Object.keys(restored.controlCenterItemModes).length, 0)
        compare(restored.controlCenterShowAll, false)
    }

    function test_edgeMarginPersistsAndClamps() {
        const settings = createTemporaryObject(settingsFixture, test)
        // A fresh profile sits just off the edge and reserves its space, so an
        // existing Plasma panel does not cover the dock.
        compare(settings.edgeMargin, 4)
        compare(settings.panelMode, "reserve")
        settings.edgeMargin = 24
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.edgeMargin, 24)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.edgeMargin, 24)
        // A profile from before the field keeps the default instead of zero.
        verify(restored.restore({version: 20}))
        compare(restored.edgeMargin, 4)
        // An out-of-range stored value is ignored, and an assignment is clamped.
        verify(restored.restore({version: 22, edgeMargin: 90}))
        compare(restored.edgeMargin, 4)
        verify(restored.restore({version: 22, edgeMargin: -3}))
        compare(restored.edgeMargin, 4)
        restored.edgeMargin = 60
        compare(restored.edgeMargin, 48)
        restored.edgeMargin = -5
        compare(restored.edgeMargin, 0)
    }
    function test_clockPresetsPersistAndOldProfilesUseRegionalFormats() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.topBarClockTimeFormat, "system")
        compare(settings.topBarClockDateFormat, "system")
        settings.topBarClockTimeFormat = "24h-seconds"
        settings.topBarClockDateFormat = "named-long"
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.topBarClockTimeFormat, "24h-seconds")
        compare(data.topBarClockDateFormat, "named-long")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.topBarClockTimeFormat, "24h-seconds")
        compare(restored.topBarClockDateFormat, "named-long")
        // A profile that predates the preference keeps the regional formats.
        verify(restored.restore({version: 18}))
        compare(restored.topBarClockTimeFormat, "system")
        compare(restored.topBarClockDateFormat, "system")
        // Unknown stored values fall back to the regional defaults instead of
        // reaching the clock formatter.
        verify(restored.restore({version: 18, topBarClockTimeFormat: "12h",
            topBarClockDateFormat: "long"}))
        compare(restored.topBarClockTimeFormat, "system")
        compare(restored.topBarClockDateFormat, "system")
        restored.topBarClockTimeFormat = "bogus"
        compare(restored.topBarClockTimeFormat, "system")
        restored.topBarClockDateFormat = "bogus"
        compare(restored.topBarClockDateFormat, "system")
        // Clock well alignment, popup mode, and standby pill toggles persist and validate.
        compare(settings.topBarClockAlignment, "center")
        compare(settings.topBarClockPopupMode, "balloon")
        compare(settings.topBarClockShowCpuPill, true)
        compare(settings.topBarClockShowMediaPill, true)
        compare(settings.topBarClockMediaSpectrumMulticolor, true)
        compare(settings.topBarClockMediaArtworkStyle, "rounded")
        compare(settings.topBarThirdPartyTrayEnabled, true)
        settings.topBarClockAlignment = "right"
        settings.topBarClockPopupMode = "calendar"
        settings.topBarClockShowCpuPill = false
        settings.topBarClockShowMediaPill = false
        settings.topBarClockMediaSpectrumMulticolor = false
        settings.topBarClockMediaArtworkStyle = "cd"
        settings.topBarThirdPartyTrayEnabled = false
        const balloonSnap = JSON.parse(JSON.stringify(settings.snapshot()))
        verify(restored.restore(balloonSnap))
        compare(restored.topBarClockAlignment, "right")
        compare(restored.topBarClockPopupMode, "calendar")
        compare(restored.topBarClockShowCpuPill, false)
        compare(restored.topBarClockShowMediaPill, false)
        compare(restored.topBarClockMediaSpectrumMulticolor, false)
        compare(restored.topBarClockMediaArtworkStyle, "cd")
        compare(restored.topBarThirdPartyTrayEnabled, false)
        restored.topBarClockAlignment = "invalid"
        restored.topBarClockPopupMode = "invalid"
        restored.topBarClockMediaArtworkStyle = "invalid"
        compare(restored.topBarClockAlignment, "center")
        compare(restored.topBarClockPopupMode, "balloon")
        compare(restored.topBarClockMediaArtworkStyle, "rounded")

        // Per-application tray visibility modes normalize, persist, and reset cleanly.
        verify(settings.setTopBarTrayItemMode("Steam", "hidden"))
        verify(settings.setTopBarTrayItemMode("Notificador de Discover_org.kde.DiscoverNotifier", "shown"))
        compare(settings.topBarTrayItemModes["steam"], "hidden")
        compare(settings.topBarTrayItemModes["org.kde.discovernotifier"], "shown")
        const traySnap = JSON.parse(JSON.stringify(settings.snapshot()))
        verify(restored.restore(traySnap))
        compare(restored.topBarTrayItemModes["steam"], "hidden")
        compare(restored.topBarTrayItemModes["org.kde.discovernotifier"], "shown")
        verify(restored.setTopBarTrayItemMode("steam", "auto"))
        verify(restored.topBarTrayItemModes["steam"] === undefined)
    }

    function test_menuPresentationSetting() {
        const view = createTemporaryObject(fixture, test)
        verify(view !== null)
        const combo = findChild(view, "menuPresentation")
        const sessionToggle = findChild(view, "menuShowSessionControls")
        verify(combo !== null)
        verify(sessionToggle !== null)
        compare(combo.currentIndex, 0)
        compare(sessionToggle.enabled, false)
        compare(sessionToggle.checked, true)
        combo.currentIndex = 1
        combo.activated(1)
        compare(view.settings.menuPresentation, "compact")
        compare(sessionToggle.enabled, true)
        compare(JSON.parse(JSON.stringify(view.settings.snapshot())).menuPresentation, "compact")
        sessionToggle.checked = false
        sessionToggle.toggled()
        compare(view.settings.menuShowSessionControls, false)
        compare(JSON.parse(JSON.stringify(view.settings.snapshot())).menuShowSessionControls, false)
        // An older profile keeps the reference presentation; a known value is
        // restored and an unknown one falls back instead of reaching the menu.
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore({version: 17}))
        compare(restored.menuPresentation, "normal")
        compare(restored.menuShowSessionControls, true)
        verify(restored.restore({version: 18, menuPresentation: "compact", menuShowSessionControls: false}))
        compare(restored.menuPresentation, "compact")
        compare(restored.menuShowSessionControls, false)
        verify(restored.restore({version: 18, menuPresentation: "unknown", menuShowSessionControls: "no"}))
        compare(restored.menuPresentation, "compact")
        compare(restored.menuShowSessionControls, false)
        restored.menuPresentation = "bogus"
        compare(restored.menuPresentation, "normal")
    }

    function test_menuHoverHopPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        // A fresh profile jumps; a saved choice still wins over the default.
        compare(settings.menuHoverAnimation, "hop")
        verify(settings.restore({version: 18, menuHoverAnimation: "pulse"}))
        compare(settings.menuHoverAnimation, "pulse")
        verify(settings.restore({version: 18, menuHoverAnimation: "hop"}))
        compare(settings.menuHoverAnimation, "hop")
        compare(JSON.parse(JSON.stringify(settings.snapshot())).menuHoverAnimation, "hop")
        // The value survives a snapshot round trip and an unknown value is ignored.
        verify(settings.restore({version: 18, menuHoverAnimation: "unknown"}))
        compare(settings.menuHoverAnimation, "hop")
        settings.menuHoverAnimation = "bogus"
        compare(settings.menuHoverAnimation, "hop")
        const view = createTemporaryObject(fixture, test)
        view.settings.menuHoverAnimation = "hop"
        const combo = findChild(view, "menuHoverAnimation")
        verify(combo !== null)
        compare(combo.currentIndex, 4)
    }

    function test_menuTextShadowPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        // A fresh profile keeps the dock menu sharp; an existing profile that
        // saved the shadow explicitly keeps its choice below.
        compare(settings.menuTextShadow, false)
        // A profile written before the key existed keeps the fresh default.
        const legacy = createTemporaryObject(settingsFixture, test)
        verify(legacy.restore({version: 16}))
        compare(legacy.menuTextShadow, false)
        verify(settings.restore({version: 17, menuTextShadow: true}))
        compare(settings.menuTextShadow, true)
        const shadowed = JSON.parse(JSON.stringify(settings.snapshot()))
        const kept = createTemporaryObject(settingsFixture, test)
        verify(kept.restore(shadowed))
        compare(kept.menuTextShadow, true)
        verify(settings.restore({version: 16, menuTextShadow: false}))
        compare(settings.menuTextShadow, false)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuTextShadow, false)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.menuTextShadow, false)
        // A non-boolean value keeps the current choice.
        verify(restored.restore({version: 16, menuTextShadow: "yes"}))
        compare(restored.menuTextShadow, false)
    }
    function test_windowMinimizeReactionPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.windowMinimizeReaction, "none")
        settings.windowMinimizeReaction = "slowBounce"
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.windowMinimizeReaction, "slowBounce")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore({version: 17, windowMinimizeReaction: "lateralRipple"}))
        compare(restored.windowMinimizeReaction, "lateralRipple")
        // An unknown imported value keeps the current choice.
        verify(restored.restore({version: 17, windowMinimizeReaction: "swing"}))
        compare(restored.windowMinimizeReaction, "lateralRipple")
        // A direct assignment outside the known modes falls back to the default.
        restored.windowMinimizeReaction = "swing"
        compare(restored.windowMinimizeReaction, "none")
    }
    function test_menuShowDockDefaultsOffAndKeepsAStoredChoice() {
        const settings = createTemporaryObject(settingsFixture, test)
        // The fullscreen menu covers the dock unless the profile opts in.
        compare(settings.menuShowDock, false)
        verify(settings.restore({version: 18, menuShowDock: true}))
        compare(settings.menuShowDock, true)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuShowDock, true)
        // A non-boolean value keeps the current choice.
        verify(settings.restore({version: 18, menuShowDock: "no"}))
        compare(settings.menuShowDock, true)
    }
    function test_menuIgnoreShortcutInFullscreenDefaultsOffAndPersists() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.menuIgnoreShortcutInFullscreen, false)
        verify(settings.restore({version: 24, menuIgnoreShortcutInFullscreen: true}))
        compare(settings.menuIgnoreShortcutInFullscreen, true)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuIgnoreShortcutInFullscreen, true)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.menuIgnoreShortcutInFullscreen, true)
        verify(restored.restore({version: 24, menuIgnoreShortcutInFullscreen: "yes"}))
        compare(restored.menuIgnoreShortcutInFullscreen, true)
    }
    function test_menuShowDockButtonPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.menuShowDockButton, true)
        verify(settings.restore({version: 16, menuShowDockButton: false}))
        compare(settings.menuShowDockButton, false)
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuShowDockButton, false)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.menuShowDockButton, false)
        // A non-boolean value keeps the current choice.
        verify(restored.restore({version: 16, menuShowDockButton: "no"}))
        compare(restored.menuShowDockButton, false)
    }
    function test_closeButtonHiddenPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.menuCloseButtonPosition, "right")
        verify(settings.restore({version: 16, menuCloseButtonPosition: "hidden"}))
        compare(settings.menuCloseButtonPosition, "hidden")
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.menuCloseButtonPosition, "hidden")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.menuCloseButtonPosition, "hidden")
        // An unknown position keeps the previous value.
        verify(restored.restore({version: 16, menuCloseButtonPosition: "center"}))
        compare(restored.menuCloseButtonPosition, "hidden")
    }
    function test_popupAppearancePersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.popupScale, 1)
        // Zero means the theme's icon, so an untouched profile follows Plasma.
        compare(settings.popupIconSize, 0)
        compare(settings.popupListIconSize, 0)
        compare(settings.popupFanIconSize, 0)
        compare(settings.popupHeightPercent, 80)
        settings.popupScale = 1.15
        settings.popupIconSize = 64
        settings.popupListIconSize = 40
        settings.popupFanIconSize = 34
        settings.popupHeightPercent = 50
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.popupScale, 1.15)
        compare(restored.popupIconSize, 64)
        compare(restored.popupListIconSize, 40)
        compare(restored.popupFanIconSize, 34)
        compare(restored.popupHeightPercent, 50)
        // Out-of-range values keep the profile intact instead of clamping it to
        // a size the popup cannot honour.
        verify(restored.restore({version: 11, popupScale: 4, popupIconSize: 4,
            popupListIconSize: 200, popupFanIconSize: 8, popupHeightPercent: 200}))
        compare(restored.popupScale, 1.15)
        compare(restored.popupIconSize, 64)
        compare(restored.popupListIconSize, 40)
        compare(restored.popupFanIconSize, 34)
        compare(restored.popupHeightPercent, 50)
        restored.reset()
        compare(restored.popupScale, 1)
        compare(restored.popupIconSize, 0)
        compare(restored.popupListIconSize, 0)
        compare(restored.popupFanIconSize, 0)
        compare(restored.popupHeightPercent, 80)
    }
    function test_popupFanShapePersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.popupFanRowLimit, 6)
        compare(settings.popupFanRowAngle, 1.3)
        settings.popupFanRowLimit = 10
        settings.popupFanRowAngle = -2.4
        compare(settings.popupFanSpeedPercent, 100)
        settings.popupFanSpeedPercent = 150
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.popupFanRowLimit, 10)
        compare(restored.popupFanRowAngle, -2.4)
        compare(restored.popupFanSpeedPercent, 150)
        // Values no control can show leave the profile as it was.
        verify(restored.restore({version: 24,
            popupFanRowLimit: 40, popupFanRowAngle: -4, popupFanSpeedPercent: 10}))
        compare(restored.popupFanRowLimit, 10)
        compare(restored.popupFanRowAngle, -2.4)
        compare(restored.popupFanSpeedPercent, 150)
        restored.reset()
        compare(restored.popupFanRowLimit, 6)
        compare(restored.popupFanRowAngle, 1.3)
        compare(restored.popupFanSpeedPercent, 100)
    }
    function test_recentApplicationsPresentationPersistence() {
        const settings = createTemporaryObject(settingsFixture, test)
        // The container is the first-run presentation, with the flat list view.
        compare(settings.recentApplicationsPresentation, "container")
        compare(settings.recentApplicationsContainerLayout, "list")
        compare(settings.effectiveRecentApplicationsLayout, "list")
        settings.recentApplicationsPresentation = "icons"
        settings.recentApplicationsContainerLayout = "fan"
        compare(settings.effectiveRecentApplicationsLayout, "fan")
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.recentApplicationsPresentation, "icons")
        compare(data.recentApplicationsContainerLayout, "fan")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.recentApplicationsPresentation, "icons")
        compare(restored.recentApplicationsContainerLayout, "fan")
        // A stored fan cannot unfold from a side edge; the stored value survives.
        restored.dockEdge = "left"
        compare(restored.effectiveRecentApplicationsLayout, "grid")
        compare(restored.recentApplicationsContainerLayout, "fan")
        restored.dockEdge = "bottom"
        compare(restored.effectiveRecentApplicationsLayout, "fan")
        // Unknown values keep the last valid choice instead of clearing it.
        verify(restored.restore({version: 13, recentApplicationsPresentation: "window",
            recentApplicationsContainerLayout: "carousel"}))
        compare(restored.recentApplicationsPresentation, "icons")
        compare(restored.recentApplicationsContainerLayout, "fan")
        // A version 12 profile from before the fields existed keeps the defaults.
        const legacy = createTemporaryObject(settingsFixture, test)
        verify(legacy.restore({version: 12, recentApplicationsCount: 7}))
        compare(legacy.recentApplicationsCount, 7)
        compare(legacy.recentApplicationsPresentation, "container")
        compare(legacy.recentApplicationsContainerLayout, "list")
        // Invalid assignments fall back to the default immediately.
        legacy.recentApplicationsPresentation = "window"
        compare(legacy.recentApplicationsPresentation, "container")
        legacy.recentApplicationsContainerLayout = "carousel"
        compare(legacy.recentApplicationsContainerLayout, "list")
        legacy.reset()
        compare(legacy.recentApplicationsPresentation, "container")
        compare(legacy.recentApplicationsContainerLayout, "list")
    }
    function test_folderContainers() {
        const settings = createTemporaryObject(settingsFixture, test)
        // The built-in containers keep the empty path the native model
        // resolves to their standard location.
        compare(settings.container("item:downloads").id, "downloads")
        compare(settings.container("item:downloads").path, "")
        compare(settings.container("item:folder:home").id, "home")
        compare(settings.container("item:folder:home").path, "")
        compare(settings.container("item:folder:home").icon, "user-home")
        compare(settings.container("item:folder:home").layout, "fan")
        compare(settings.container("item:folder:home").sortMode, "name")
        // The first-run Home container lists the standard user folders as
        // places to go, so it does not enter them; Downloads keeps browsing.
        compare(settings.container("item:folder:home").browseSubfolders, false)
        compare(settings.containerBrowseSubfolders("item:folder:home"), false)
        compare(settings.containerBrowseSubfolders("item:downloads"), true)
        compare(settings.removeContainer("item:folder:home"), false)
        compare(settings.container("files"), null)
        // No folder is kept in memory unless its owner asks for it.
        compare(settings.containerMemoryMode("item:downloads"), "none")
        compare(settings.containerMemoryMode("item:folder:home"), "none")
        // A chosen folder is stored, addressable and validated.
        const id = settings.addContainer("/tmp/owned", "owned", "folder")
        compare(id, "item:folder:folder-1")
        compare(settings.container(id).path, "/tmp/owned")
        compare(settings.addContainer("relative/path", "x", ""), "")
        verify(settings.setContainerPath(id, "/tmp/other"))
        compare(settings.container(id).path, "/tmp/other")
        compare(settings.setContainerPath(id, "relative"), false)
        compare(settings.container(id).path, "/tmp/other")
        compare(settings.setContainerPath("files", "/tmp/other"), false)
        // The persisted profile carries the containers and still round-trips.
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.containers.length, 3)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.container(id).path, "/tmp/other")
        restored.containers = []
        verify(restored.restore(data))
        compare(restored.containers.length, 3)
    }
    function test_savedProfileKeepsItsContainersWithoutHome() {
        const settings = createTemporaryObject(settingsFixture, test)
        const data = {
            version: 11,
            downloadsView: "grid",
            containers: [{id: "downloads", path: "", title: "Downloads",
                icon: "folder-downloads", layout: "grid", sortMode: "modified"}],
            pinnedIds: ["files", "item:downloads", "item:trash"]
        }
        verify(settings.restore(data))
        compare(settings.container("item:folder:home"), null)
        compare(settings.containers.length, 1)
        compare(settings.pinnedIds.join(","), "files,item:downloads,item:trash")
    }
    function test_containerMemoryMode() {
        const settings = createTemporaryObject(settingsFixture, test)
        const id = settings.addContainer("/tmp/owned", "owned", "folder")
        compare(settings.containerMemoryMode(id), "none")
        verify(settings.setContainerMemoryMode(id, "afterOpen"))
        compare(settings.containerMemoryMode(id), "afterOpen")
        compare(settings.setContainerMemoryMode(id, "afterOpen"), false)
        compare(settings.setContainerMemoryMode(id, "always"), false)
        compare(settings.setContainerMemoryMode("files", "startup"), false)
        verify(settings.setContainerMemoryMode("item:downloads", "startup"))
        // Other edits keep the mode, and the profile round-trips it.
        verify(settings.setContainerSortMode(id, "name"))
        compare(settings.containerMemoryMode(id), "afterOpen")
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.containerMemoryMode(id), "afterOpen")
        compare(restored.containerMemoryMode("item:downloads"), "startup")
        compare(restored.containerMemoryMode("item:folder:home"), "none")
        // Older profiles read as "none"; an unknown mode rejects the containers.
        const legacy = createTemporaryObject(settingsFixture, test)
        verify(legacy.restore({version: 11, containers: [{id: "downloads", path: "",
            title: "Downloads", icon: "folder-downloads", layout: "grid", sortMode: "modified"}]}))
        compare(legacy.containerMemoryMode("item:downloads"), "none")
        data.containers[0].memoryMode = "always"
        const rejected = createTemporaryObject(settingsFixture, test)
        verify(rejected.restore(data))
        compare(rejected.containers.length, 2)
        compare(rejected.containerMemoryMode("item:downloads"), "none")
    }
    function test_containerHiddenEntries() {
        const settings = createTemporaryObject(settingsFixture, test)
        const id = settings.addContainer("/tmp/owned", "owned", "folder")
        compare(settings.containerHiddenEntries(id), [])
        // The list holds entry names only, so a stored value cannot name a path.
        verify(settings.setContainerHiddenEntries(id, ["skip.txt", "photo.jpg"]))
        compare(settings.containerHiddenEntries(id), ["skip.txt", "photo.jpg"])
        compare(settings.setContainerHiddenEntries(id, ["skip.txt", "photo.jpg"]), false)
        compare(settings.setContainerHiddenEntries(id, ["../escape"]), false)
        compare(settings.setContainerHiddenEntries(id, ["nested/file"]), false)
        compare(settings.containerHiddenEntries(id), ["skip.txt", "photo.jpg"])
        // Every other container edit keeps the selection.
        verify(settings.setContainerPath(id, "/tmp/other"))
        verify(settings.setContainerLayout(id, "list"))
        verify(settings.setContainerSortMode(id, "name"))
        compare(settings.containerHiddenEntries(id), ["skip.txt", "photo.jpg"])
        // An empty list means "show everything".
        verify(settings.setContainerHiddenEntries(id, []))
        compare(settings.containerHiddenEntries(id), [])
        // The profile round-trips the field and a schema-8 profile keeps none.
        verify(settings.setContainerHiddenEntries(id, ["skip.txt"]))
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.containerHiddenEntries(id), ["skip.txt"])
        data.version = 8
        const legacy = createTemporaryObject(settingsFixture, test)
        verify(legacy.restore(data))
        compare(legacy.containerHiddenEntries(id), [])
    }
    function test_topPanelIsOptInAndOffByDefault() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.topBarEnabled, false)
        compare(settings.topBarVisibility, "reserve")
        compare(settings.topBarOverMenu, false)
        compare(settings.topBarScreenMode, "dock")
        compare(settings.topBarDesktopMode, "all")
        compare(settings.topBarActivityMode, "all")
        compare(settings.topBarOpacity, "adaptive")
        compare(settings.topBarFloating, "panel")
        compare(settings.topBarHeight, 48)
        compare(settings.topBarIconSize, 22)
        compare(settings.controlCenterMode, "auto")
        compare(settings.controlCenterCustom, false)
        compare(settings.controlCenterScale, 100)
        compare(settings.topBarMenuButtonIcon, "start-here-kde")
        compare(settings.topBarMenuButtonShowText, true)
        compare(settings.topBarMenuButtonText, "")
        settings.topBarEnabled = true
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.topBarEnabled, true)
        // A profile written before the field existed turns the panel off even
        // when the live settings had it on.
        const restored = createTemporaryObject(settingsFixture, test)
        restored.topBarEnabled = true
        verify(restored.restore({version: 16}))
        compare(restored.topBarEnabled, false)
        verify(restored.restore({version: 17, topBarEnabled: true,
            topBarVisibility: "overlay", topBarOverMenu: true,
            topBarScreenMode: "selected", topBarSelectedScreens: ["eDP-1"],
            topBarDesktopMode: "selected", topBarSelectedDesktops: ["d1"],
            topBarActivityMode: "selected", topBarSelectedActivities: ["a1"],
            topBarOpacity: "adaptive", topBarFloating: "none"}))
        compare(restored.topBarEnabled, true)
        compare(restored.topBarVisibility, "overlay")
        compare(restored.topBarOverMenu, true)
        compare(restored.topBarScreenMode, "selected")
        compare(restored.topBarSelectedScreens, ["eDP-1"])
        compare(restored.topBarDesktopMode, "selected")
        compare(restored.topBarActivityMode, "selected")
        compare(restored.topBarOpacity, "adaptive")
        compare(restored.topBarFloating, "none")
        // A profile without the new fields keeps the previous floating defaults.
        verify(restored.restore({version: 17, topBarEnabled: true}))
        compare(restored.topBarVisibility, "reserve")
        compare(restored.topBarOverMenu, false)
        compare(restored.topBarScreenMode, "dock")
        compare(restored.topBarDesktopMode, "all")
        compare(restored.topBarActivityMode, "all")
        compare(restored.topBarOpacity, "adaptive")
        compare(restored.topBarFloating, "panel")
        compare(restored.topBarHeight, 48)
        compare(restored.topBarIconSize, 22)
        compare(restored.controlCenterMode, "auto")
        compare(restored.controlCenterCustom, false)
        compare(restored.controlCenterScale, 100)
        compare(restored.topBarMenuButtonIcon, "start-here-kde")
        compare(restored.topBarMenuButtonShowText, true)
        compare(restored.topBarMenuButtonText, "")
        // Reset restores the first-run value.
        restored.reset()
        compare(restored.topBarEnabled, false)
    }
    function test_controlCenterModesAndLegacyScaleMigration() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.controlCenterMode, "auto")
        compare(settings.controlCenterCustom, false)
        compare(settings.controlCenterScale, 100)
        // A profile that only stored the old numeric percentage migrates to
        // Custom with that exact value, including 100 %.
        verify(settings.restore({version: 17, controlCenterScale: 120}))
        compare(settings.controlCenterMode, "medium")
        compare(settings.controlCenterCustom, true)
        compare(settings.controlCenterScale, 120)
        verify(settings.restore({version: 17, controlCenterScale: 100}))
        compare(settings.controlCenterMode, "medium")
        compare(settings.controlCenterCustom, true)
        compare(settings.controlCenterScale, 100)
        // An explicit new mode wins and does not turn Custom on.
        verify(settings.restore({version: 17, controlCenterMode: "large"}))
        compare(settings.controlCenterMode, "large")
        compare(settings.controlCenterCustom, false)
        compare(settings.controlCenterScale, 100)
        verify(settings.restore({version: 17, controlCenterMode: "small",
            controlCenterCustom: true, controlCenterScale: 75}))
        compare(settings.controlCenterMode, "small")
        compare(settings.controlCenterCustom, true)
        compare(settings.controlCenterScale, 75)
        // An invalid explicit mode is not silently turned into a different
        // mode: it falls back to Auto while keeping the valid percentage.
        verify(settings.restore({version: 17, controlCenterMode: "bogus",
            controlCenterScale: 120}))
        compare(settings.controlCenterMode, "auto")
        compare(settings.controlCenterCustom, false)
        compare(settings.controlCenterScale, 120)
        // The current document round-trips all three fields.
        settings.controlCenterMode = "full"
        settings.controlCenterCustom = true
        settings.controlCenterScale = 150
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.controlCenterMode, "full")
        compare(data.controlCenterCustom, true)
        compare(data.controlCenterScale, 150)
        verify(settings.restore(data))
        compare(settings.controlCenterMode, "full")
        compare(settings.controlCenterCustom, true)
        compare(settings.controlCenterScale, 150)
        settings.reset()
        compare(settings.controlCenterMode, "auto")
        compare(settings.controlCenterCustom, false)
        compare(settings.controlCenterScale, 100)
    }
    function test_menuButtonSettingsAndProfileRoundTrip() {
        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.topBarMenuButtonIcon, "start-here-kde")
        compare(settings.topBarMenuButtonShowText, true)
        compare(settings.topBarMenuButtonText, "")
        settings.topBarMenuButtonIcon = "folder"
        settings.topBarMenuButtonShowText = false
        settings.topBarMenuButtonText = "Inicio"
        let data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.topBarMenuButtonIcon, "folder")
        compare(data.topBarMenuButtonShowText, false)
        compare(data.topBarMenuButtonText, "Inicio")
        verify(settings.restore(data))
        compare(settings.topBarMenuButtonIcon, "folder")
        compare(settings.topBarMenuButtonShowText, false)
        compare(settings.topBarMenuButtonText, "Inicio")
        // Existing profiles without the keys keep the first-run icon/text.
        verify(settings.restore({version: 16, sizePercent: 125}))
        compare(settings.topBarMenuButtonIcon, "start-here-kde")
        compare(settings.topBarMenuButtonShowText, true)
        compare(settings.topBarMenuButtonText, "")
        // Invalid values fall back; an explicit false/empty is respected.
        verify(settings.restore({version: 17, topBarMenuButtonIcon: 5,
            topBarMenuButtonShowText: "yes", topBarMenuButtonText: "line\nbreak"}))
        compare(settings.topBarMenuButtonIcon, "start-here-kde")
        compare(settings.topBarMenuButtonShowText, true)
        compare(settings.topBarMenuButtonText, "")
        verify(settings.restore({version: 17, topBarMenuButtonIcon: "folder",
            topBarMenuButtonShowText: false, topBarMenuButtonText: ""}))
        compare(settings.topBarMenuButtonIcon, "folder")
        compare(settings.topBarMenuButtonShowText, false)
        compare(settings.topBarMenuButtonText, "")
        settings.reset()
        compare(settings.topBarMenuButtonIcon, "start-here-kde")
        compare(settings.topBarMenuButtonShowText, true)
        compare(settings.topBarMenuButtonText, "")
    }
    function test_topPanelSwitchEditsTheSettings() {
        const view = createTemporaryObject(fixture, test)
        const general = findChild(view, "settingsDockGeneral")
        const panel = findChild(view, "settingsDockPanel")
        verify(findChild(general, "topBarEnabled") === null)
        const toggle = findChild(panel, "topBarEnabled")
        verify(toggle !== null)
        compare(toggle.checked, false)
        compare(toggle.Accessible.name, "Show top panel")
        toggle.checked = true
        compare(view.settings.topBarEnabled, true)
        toggle.checked = false
        compare(view.settings.topBarEnabled, false)
    }
    function test_screenAndDesktopPreferences() {        const settings = createTemporaryObject(settingsFixture, test)
        compare(settings.screenMode, "all")
        compare(settings.avoidInnerEdgeAutoHide, true)
        settings.screenMode = "selected"
        settings.selectedScreens = ["DP-1", "HDMI-A-1"]
        settings.desktopMode = "selected"
        settings.selectedDesktops = ["1", "2"]
        settings.activityMode = "selected"
        settings.selectedActivities = ["activity-a"]
        settings.runningMarkersFollowDesktop = true
        settings.avoidInnerEdgeAutoHide = false
        const data = JSON.parse(JSON.stringify(settings.snapshot()))
        compare(data.version, 24)
        compare(data.selectedScreens.length, 2)
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(data))
        compare(restored.screenMode, "selected")
        compare(restored.selectedScreens.join(","), "DP-1,HDMI-A-1")
        compare(restored.selectedDesktops.join(","), "1,2")
        compare(restored.selectedActivities.join(","), "activity-a")
        compare(restored.runningMarkersFollowDesktop, true)
        compare(restored.avoidInnerEdgeAutoHide, false)
        // Invalid values are ignored, never applied partially.
        verify(restored.restore({version: 12, screenMode: "primary", selectedScreens: "DP-1",
            desktopMode: "current", selectedDesktops: [{}], selectedActivities: new Array(17).fill("a"),
            runningMarkersFollowDesktop: "yes"}))
        compare(restored.screenMode, "selected")
        compare(restored.selectedScreens.join(","), "DP-1,HDMI-A-1")
        compare(restored.desktopMode, "selected")
        compare(restored.runningMarkersFollowDesktop, true)
        settings.screenMode = "primary"
        compare(settings.screenMode, "all")
        settings.desktopMode = "current"
        compare(settings.desktopMode, "all")
        settings.activityMode = "current"
        compare(settings.activityMode, "all")
        // A schema-11 profile keeps the new defaults.
        const legacy = createTemporaryObject(settingsFixture, test)
        verify(legacy.restore({version: 11}))
        compare(legacy.screenMode, "all")
        compare(legacy.desktopMode, "all")
        compare(legacy.activityMode, "all")
        compare(legacy.avoidInnerEdgeAutoHide, true)
    }
    function test_placementControls() {
        const view = createTemporaryObject(placementFixture, test)
        const settings = view.settings
        view.screens = [{name: "DP-1", model: "Test panel"},
            {name: "HDMI-A-1", model: "External panel"}]
        settings.screenMode = "selected"
        const screen = findChild(view, "screen-DP-1")
        verify(screen !== null)
        screen.checked = true
        screen.clicked()
        compare(settings.selectedScreens.join(","), "DP-1")
        screen.checked = false
        screen.clicked()
        compare(settings.selectedScreens.length, 0)
        settings.desktopMode = "selected"
        const desktop = findChild(view, "desktop-2")
        verify(desktop !== null)
        desktop.checked = true
        compare(settings.selectedDesktops.join(","), "2")
        settings.activityMode = "selected"
        const activity = findChild(view, "activity-work")
        verify(activity !== null)
        activity.checked = true
        compare(settings.selectedActivities.join(","), "work")
        const markers = findChild(view, "runningMarkersFollowDesktop")
        verify(markers !== null)
        markers.checked = true
        compare(settings.runningMarkersFollowDesktop, true)
    }
    function test_disconnectedSelectionShowsFallback() {
        const view = createTemporaryObject(placementFixture, test)
        const settings = view.settings
        settings.screenMode = "selected"
        settings.selectedScreens = ["HDMI-A-1"]
        // The saved screen is unplugged and stays visible as unavailable.
        const missing = findChild(view, "screenMissing-HDMI-A-1")
        verify(missing !== null)
        verify(missing.checked)
        verify(!missing.enabled)
        // The connected screen carries the temporary fallback marker.
        const fallback = findChild(view, "screen-DP-1")
        verify(fallback !== null)
        verify(fallback.text.indexOf("Fallback") >= 0)
        verify(!fallback.checked)
        // Checking it turns the fallback into the saved selection.
        fallback.checked = true
        fallback.clicked()
        compare(settings.selectedScreens.join(","), "DP-1")
        // A configured screen that reconnects clears the fallback marker.
        settings.selectedScreens = ["HDMI-A-1"]
        view.screens = [{name: "DP-1", model: "Test panel"},
            {name: "HDMI-A-1", model: "External panel"}]
        const reconnected = findChild(view, "screen-HDMI-A-1")
        verify(reconnected !== null)
        verify(reconnected.checked)
        verify(reconnected.text.indexOf("Fallback") < 0)
        settings.selectedScreens = ["DP-1"]
        compare(fallback.text.indexOf("Fallback"), -1)
    }
    function test_placementCardScrollsAboveTheFooter() {
        const view = createTemporaryObject(placementFixture, test,
            {height: Kirigami.Units.gridUnit * 30})
        view.currentPage = 8
        const page = findChild(view, "settingsDockPage")
        const viewport = findChild(view, "settingsDockViewport")
        const last = findChild(view, "avoidInnerEdgeAutoHide")
        verify(page !== null && viewport !== null && last !== null)
        compare(viewport.contentHeight, page.implicitHeight)
        compare(viewport.bottomMargin, 0)
        viewport.contentY = Math.max(0, viewport.contentHeight - viewport.height)
        const bottom = last.mapToItem(viewport, 0, last.height).y
        verify(bottom <= viewport.height + 1)
    }

    function test_pinnedIdHelpersKeepTrashLastAndEnforceTheLimit() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.pinnedIds = ["files", "item:trash"]
        verify(settings.addPinnedId("kate"))
        compare(settings.pinnedIds, ["files", "kate", "item:trash"])
        verify(!settings.addPinnedId("kate"))
        verify(settings.removePinnedId("kate"))
        compare(settings.pinnedIds, ["files", "item:trash"])
        settings.pinnedIds = ["item:trash"]
        verify(settings.addPinnedId("files"))
        compare(settings.pinnedIds, ["files", "item:trash"])
        settings.pinnedIds = []
        for (let index = 0; index < 32; ++index)
            verify(settings.addPinnedId("desktop:app" + index))
        verify(!settings.addPinnedId("desktop:extra"))
        compare(settings.pinnedIds.length, 32)
    }

    Component {
        id: traySettingsMockFixture
        QtObject {
            property ListModel allItems: ListModel {
                ListElement { itemId: "steam"; title: "Steam"; toolTipTitle: "Steam"; iconSource: "steam"; status: "Active" }
                ListElement { itemId: "telegram"; title: "Telegram"; toolTipTitle: "Telegram"; iconSource: "telegram"; status: "Passive" }
                ListElement { itemId: "chrome_status_icon_1"; title: "ChatGPT"; toolTipTitle: "ChatGPT"; iconSource: "applications-internet"; status: "Active" }
            }
            property var items: allItems
        }
    }

    Component {
        id: traySettingsCardFixture
        PunchiTopBarTraySettingsCard { width: 520 }
    }

    function test_topBarTraySettingsCardListsLiveAndSavedApps() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.setTopBarTrayItemMode("discord", "hidden")
        const mockTray = createTemporaryObject(traySettingsMockFixture, test)
        const card = createTemporaryObject(traySettingsCardFixture, test.parent,
            { settings: settings, systemTray: mockTray })
        verify(waitForRendering(card))

        const masterToggle = findChild(card, "topBarThirdPartyTrayEnabled")
        const steamSelector = findChild(card, "topBarTrayMode-steam")
        const telegramSelector = findChild(card, "topBarTrayMode-telegram")
        const chatgptSelector = findChild(card, "topBarTrayMode-chatgpt")
        const chatgptIcon = findChild(card, "topBarTrayMode-chatgpt-icon")
        const discordSelector = findChild(card, "topBarTrayMode-discord")
        const resetButton = findChild(card, "topBarTrayModesReset")
        verify(masterToggle !== null && masterToggle.checked)
        verify(steamSelector !== null && telegramSelector !== null
            && chatgptSelector !== null && discordSelector !== null)
        verify(findChild(card, "topBarTrayMode-chrome_status_icon_1") === null)
        verify(chatgptIcon !== null && chatgptIcon.visible)
        verify(resetButton !== null && resetButton.visible)

        // Switching Telegram to "Always show" saves the override; Reset clears all overrides.
        const alwaysShowBtn = findChild(card, "topBarTrayMode-telegram-option-1")
        verify(alwaysShowBtn !== null)
        mouseClick(alwaysShowBtn)
        compare(settings.topBarTrayItemModes["telegram"], "shown")

        // Hiding a Chromium/Electron tray app stores the stable title key.
        const hideChatgptBtn = findChild(card, "topBarTrayMode-chatgpt-option-2")
        verify(hideChatgptBtn !== null)
        mouseClick(hideChatgptBtn)
        compare(settings.topBarTrayItemModes["chatgpt"], "hidden")

        mouseClick(resetButton)
        compare(Object.keys(settings.topBarTrayItemModes).length, 0)
        verify(!resetButton.visible)

        // Disabling the master toggle hides the rows and reveals the disabled notice.
        masterToggle.toggle()
        compare(settings.topBarThirdPartyTrayEnabled, false)
        verify(findChild(card, "topBarTrayAppsDisabledNotice").visible)
    }

    Component {
        id: ccSettingsCatalogFixture
        QtObject {
            property int revision: 0
            property var rows: [
                {
                    appId: "files",
                    desktopId: "org.kde.dolphin.desktop",
                    name: "Dolphin",
                    iconName: "system-file-manager",
                    appIconName: "org.kde.dolphin",
                    installed: true
                },
                {
                    appId: "desktop:org.kde.kcalc.desktop",
                    desktopId: "org.kde.kcalc.desktop",
                    name: "KCalc",
                    iconName: "calc-generic",
                    appIconName: "accessories-calculator",
                    installed: true
                },
                {
                    appId: "desktop:org.example.removed.desktop",
                    desktopId: "org.example.removed.desktop",
                    name: "Removed",
                    iconName: "removed",
                    appIconName: "removed",
                    installed: false
                }
            ]
            function application(appId) {
                for (let i = 0; i < rows.length; ++i)
                    if (rows[i].appId === appId) return rows[i]
                return ({})
            }
            function applicationByDesktopId(desktopId) {
                for (let i = 0; i < rows.length; ++i)
                    if (rows[i].desktopId === desktopId && rows[i].installed) return rows[i]
                return ({})
            }
        }
    }

    Component {
        id: ccSettingsCardFixture
        PunchiControlCenterSettingsCard { width: 520 }
    }

    function test_controlCenterSettingsQuickAppsResolveByDesktopIdAndRestore() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.controlCenterPinnedApps = [
            "org.kde.kcalc.desktop",
            "org.kde.dolphin.desktop",
            "org.example.removed.desktop"
        ]
        // Round-trip through profile snapshot & restore without re-pinning.
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(JSON.parse(JSON.stringify(settings.snapshot()))))

        const catalog = createTemporaryObject(ccSettingsCatalogFixture, test)
        const card = createTemporaryObject(ccSettingsCardFixture, test.parent,
            { settings: restored, applicationCatalog: catalog })
        verify(waitForRendering(card))

        const kcalcRow = findChild(card, "controlCenterQuickAppRow-org.kde.kcalc.desktop")
        const dolphinRow = findChild(card, "controlCenterQuickAppRow-org.kde.dolphin.desktop")
        const removedRow = findChild(card, "controlCenterQuickAppRow-org.example.removed.desktop")
        verify(kcalcRow !== null && dolphinRow !== null && removedRow !== null)

        compare(kcalcRow.appTitle, "KCalc")
        compare(kcalcRow.appIcon, "accessories-calculator")
        compare(findChild(card, "controlCenterQuickAppRemove-org.kde.kcalc.desktop").Accessible.name,
            "Remove KCalc")

        compare(dolphinRow.appTitle, "Dolphin")
        compare(dolphinRow.appIcon, "org.kde.dolphin")

        // Unavailable apps keep raw ID + fallback icon and remain removable.
        compare(removedRow.appTitle, "org.example.removed.desktop")
        compare(removedRow.appIcon, "application-x-executable")
        const removeUnavailable = findChild(card, "controlCenterQuickAppRemove-org.example.removed.desktop")
        verify(removeUnavailable !== null)
        mouseClick(removeUnavailable)
        compare(restored.controlCenterPinnedApps, ["org.kde.kcalc.desktop", "org.kde.dolphin.desktop"])
    }
}
