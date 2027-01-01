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
    name: "SettingsEditing"
    when: windowShown
    PunchiClockFormat { id: clockFormat }
    Component {
        id: fixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            autostart: QtObject {
                objectName: "autostartService"
                property bool active: false
                property bool draftEnabled: false
                property bool enabled: false
                property bool available: true
                property bool trial: false
                readonly property bool dirty: active && draftEnabled !== enabled
                function begin(): void { active = true; draftEnabled = enabled }
                function cancel(): void { active = false; draftEnabled = enabled }
                function apply(): bool { enabled = draftEnabled; return true }
            }
        }
    }
    Component {
        id: placementWindowFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            screens: [{name: "DP-1", model: "Internal panel"},
                {name: "HDMI-A-1", model: "External panel"}]
            primaryScreenName: "DP-1"
            runningApplications: QtObject {
                property bool available: true
                property var virtualDesktops: [{id: 1, name: "One", current: true},
                    {id: 2, name: "Two", current: false}]
                property var activities: [{id: "work", name: "Work", current: true}]
            }
        }
    }
    Component {
        id: singleScreenWindowFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            screens: [{name: "DP-1", model: "Internal panel"}]
            primaryScreenName: "DP-1"
            runningApplications: QtObject {
                property bool available: true
                property var virtualDesktops: [{id: 1, name: "One", current: true},
                    {id: 2, name: "Two", current: false}]
                property var activities: [{id: "work", name: "Work", current: true}]
            }
        }
    }
    Component {
        id: populatedWindowFixture
        // This fixture covers the original eight application rows. Special-item
        // ordering and the new defaults have their own explicit regressions.
        PunchiSettingsWindow {
            settings: PunchiShellSettings { pinnedIds: ["files", "terminal", "browser", "kate", "systemsettings", "discover", "gwenview", "okular"] }
            applicationCatalog: PunchiDockFixtureModel {}
        }
    }
    Component {
        id: emptyItemsWindowFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings { pinnedIds: [] }
            applicationCatalog: PunchiDockFixtureModel {}
        }
    }
    Component {
        id: itemManagementWindowFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            applicationCatalog: ListModel {
                ListElement { appId: "files"; desktopId: "org.kde.dolphin"; title: "Files"; iconName: "folder" }
                ListElement { appId: "terminal"; desktopId: "org.kde.konsole"; title: "Terminal"; iconName: "utilities-terminal" }
                ListElement { appId: "item:folder:home"; desktopId: ""; title: "Home"; iconName: "user-home" }
                ListElement { appId: "browser"; desktopId: "org.mozilla.firefox"; title: "Browser"; iconName: "internet-web-browser" }
                ListElement { appId: "kate"; desktopId: "org.kde.kate"; title: "Kate"; iconName: "accessories-text-editor" }
                ListElement { appId: "systemsettings"; desktopId: "org.kde.systemsettings"; title: "System Settings"; iconName: "preferences-system" }
                ListElement { appId: "discover"; desktopId: "org.kde.discover"; title: "Discover"; iconName: "system-software-install" }
                ListElement { appId: "gwenview"; desktopId: "org.kde.gwenview"; title: "Gwenview"; iconName: "gwenview" }
                ListElement { appId: "okular"; desktopId: "org.kde.okular"; title: "Okular"; iconName: "okular" }
                ListElement { appId: "item:downloads"; desktopId: ""; title: "Downloads"; iconName: "folder-downloads" }
                ListElement { appId: "item:trash"; desktopId: ""; title: "Trash"; iconName: "user-trash" }
            }
        }
    }
    // Mirrors PunchiUpdateNotice: names only the sources that answered.
    component UpdateStub: QtObject {
        property var availableSources: ["system", "flatpak", "firmware"]
        property string backendName: "dnf5"
    }
    Component {
        id: updateNoteFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            updates: UpdateStub {}
        }
    }
    Component {
        id: noUpdateSourcesFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            updates: UpdateStub { availableSources: []; backendName: "" }
        }
    }
    Component {
        id: tilingEditorWindowFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            tilingEditor: QtObject {
                property bool available: true
                property string shortcutText: "Meta+T"
                property int opens: 0
                function open(): bool { opens += 1; return true }
            }
            minimizeEffectController: QtObject {
                property bool available: true
                property bool squashAvailable: true
                property bool magicLampAvailable: true
                property string effect: "squash"
                property var requests: []
                function setEffect(nextEffect: string): bool {
                    requests = requests.concat([nextEffect])
                    effect = nextEffect
                    return true
                }
            }
        }
    }
    Component { id: serviceFixture; PunchiSettingsEditService { settings: PunchiShellSettings {} } }
    Component { id: pinsFixture; PunchiPinnedApplications { catalog: PunchiDockFixtureModel {} pinnedIds: [] } }
    Component { id: applicationRowFixture; PunchiApplicationListRow {} }
    Component {
        id: untrackedRecentFixture
        PunchiSettingsWindow {
            id: untrackedRecentWindow
            property int trackingCalls: 0
            settings: PunchiShellSettings {}
            recentApplications: QtObject {
                property bool available: true
                property bool trackingEnabled: false
                function openTrackingSettings(): bool { untrackedRecentWindow.trackingCalls += 1; return true }
            }
        }
    }
    // Mirrors the adapter whenever the dock list is hidden: the history service
    // is not queried, so `available` reports false.
    Component {
        id: hiddenRecentFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings { recentApplicationsEnabled: false }
            recentApplications: QtObject {
                property bool available: false
                property bool trackingEnabled: true
                function setTrackingEnabled(enabled: bool): bool { trackingEnabled = enabled; return true }
                function openTrackingSettings(): bool { return true }
            }
        }
    }
    Component {
        id: trackedRecentFixture
        PunchiSettingsWindow {
            settings: PunchiShellSettings {}
            recentApplications: QtObject {
                property bool available: true
                property bool trackingEnabled: true
                property var trackingRequests: []
                function setTrackingEnabled(enabled: bool): bool {
                    trackingEnabled = enabled
                    trackingRequests = trackingRequests.concat([enabled])
                    return true
                }
                function openTrackingSettings(): bool { return true }
            }
        }
    }

    function init(): void {
        // Offscreen QPA cannot raise a real window; keep its diagnostic visible.
        // Qt 6.11 additionally reports "DelegateModel::cancel: index out range"
        // while a settings window that holds the item editor is destroyed. The
        // editor behavior is asserted by these tests and the notice has no
        // observable effect, so it is listed explicitly instead of hidden.
        failOnWarning(/^(?!This plugin does not support raise\(\)$|DelegateModel::cancel: index out range)/)
    }
    function openWindow(): var {
        const window = createTemporaryObject(fixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        return window
    }
    function control(window: var, name: string): var {
        const item = findChild(window.contentItem, name)
        verify(item !== null, name)
        return item
    }
    // The fixed reference height scrolls the General page, so a click target
    // below the fold must be brought into view first.
    function ensureVisible(window: var, item: var): void {
        const view = control(window, "dockSettingsView")
        const viewport = control(window, "settingsGeneralViewport")
        item.forceActiveFocus(Qt.TabFocusReason)
        view.ensureFocusedVisible(item)
        wait(50)
        const point = item.mapToItem(viewport, 0, 0)
        viewport.contentY = Math.max(0, Math.min(
            Math.max(0, viewport.contentHeight - viewport.height),
            point.y - viewport.height / 2))
        wait(50)
    }
    function test_windowsPageReceivesTheInjectedTilingEditor(): void {
        const window = createTemporaryObject(tilingEditorWindowFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        view.currentPage = 7
        const button = control(window, "openTilingEditor")
        tryVerify(function() { return button.visible }, 5000)
        verify(button.enabled)
        compare(button.text, "Edit tiling layout")
        compare(button.Accessible.name, "Edit tiling layout")
        const note = control(window, "tilingEditorNote")
        // The shown window renders the page, so its explanatory note is visible.
        tryVerify(function() { return note.visible }, 5000)
        compare(note.text, "Opens KWin's native tiling editor, where you can split, move or remove custom tiles and choose the direction and place of each one. KWin saves the layout. To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.")
        const shortcut = control(window, "tilingEditorShortcut")
        tryCompare(shortcut, "visible", true)
        compare(button.Accessible.description, "Meta + T")
        // Keyboard activation reaches the native intent without a pointer.
        button.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(button, "activeFocus", true)
        keyClick(Qt.Key_Space)
        tryCompare(window.tilingEditor, "opens", 1)
        // Pointer activation reaches the same handler.
        mouseClick(button)
        tryCompare(window.tilingEditor, "opens", 2)

        const combo = control(window, "windowsMinimizeEffect")
        verify(combo.enabled)
        compare(combo.Accessible.name, "Minimize windows using")
        // Default is Follow KDE ("system"), leaving KWin untouched until chosen and applied.
        compare(combo.currentIndex, 0)
        const minimizeNote = control(window, "windowsMinimizeEffectNote")
        tryVerify(function() { return minimizeNote.visible }, 5000)
        const apply = control(window, "applyDockSettings")
        compare(apply.enabled, false)
        combo.currentIndex = 3
        combo.activated(3)
        compare(window.settings.minimizeEffect, "system")
        compare(apply.enabled, true)
        mouseClick(apply)
        compare(window.settings.minimizeEffect, "magiclamp")
        compare(apply.enabled, false)
        // Switching back to Follow KDE marks dirty and persists "system" on Apply.
        combo.currentIndex = 0
        combo.activated(0)
        compare(apply.enabled, true)
        mouseClick(apply)
        compare(window.settings.minimizeEffect, "system")
        compare(window.minimizeEffectController.requests.length, 0)
    }
    function test_reopeningRestoresEstablishedDefaultSize(): void {
        const window = openWindow()
        fuzzyCompare(window.preferredHeight,
            Math.min(Kirigami.Units.gridUnit * 38, Screen.height * 0.85), 1)
        verify(window.width > window.minimumWidth)
        verify(window.height > window.minimumHeight)
        window.width = window.minimumWidth
        window.height = window.minimumHeight
        window.width = window.minimumWidth - Kirigami.Units.gridUnit * 2
        window.height = window.minimumHeight - Kirigami.Units.gridUnit
        tryCompare(window, "width", window.minimumWidth)
        tryCompare(window, "height", window.minimumHeight)
        window.close()
        tryCompare(window, "visible", false)
        window.open()
        tryVerify(function() {
            return Math.abs(window.width - window.preferredWidth) <= 1
                && Math.abs(window.height - window.preferredHeight) <= 1
        })
        verify(window.width > window.minimumWidth)
        verify(window.height > window.minimumHeight)
    }
    function showDockPage(window: var): var {
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const page = control(window, "settingsDockPage")
        const card = control(window, "dockAppearanceCard")
        // StackLayout defers arranging newly shown cards until polish; wrapped
        // help text inflates implicitHeight while card width is still unarranged.
        tryVerify(function() { return page.width > 0 && card.width >= page.width - 1 })
        verify(waitForRendering(window.contentItem))
        return page
    }
    function test_screenOptionsDoNotResizeWindow(): void {
        const window = createTemporaryObject(placementWindowFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        const page = showDockPage(window)
        const initialWidth = window.width
        const initialHeight = window.height
        const initialContentHeight = page.implicitHeight
        view.settings.screenMode = "selected"
        tryVerify(function() { return page.implicitHeight > initialContentHeight })
        compare(window.width, initialWidth)
        compare(window.height, initialHeight)
        const expandedHeight = page.implicitHeight
        view.settings.desktopMode = "selected"
        view.settings.activityMode = "selected"
        tryVerify(function() { return page.implicitHeight > expandedHeight })
        compare(window.width, initialWidth)
        compare(window.height, initialHeight)
        // Each generated list belongs under its own selector, not in one block
        // after every row.
        const screenGroup = control(window, "screenSelection")
        const desktopGroup = control(window, "desktopSelection")
        const activityGroup = control(window, "activitySelection")
        const screenY = screenGroup.mapToItem(page, 0, 0).y
        const desktopY = desktopGroup.mapToItem(page, 0, 0).y
        const activityY = activityGroup.mapToItem(page, 0, 0).y
        verify(screenY < desktopY && desktopY < activityY)
        verify(screenY >= control(window, "screenMode").mapToItem(page, 0, 0).y)
        verify(screenY < control(window, "desktopMode").mapToItem(page, 0, 0).y)
        verify(desktopY >= control(window, "desktopMode").mapToItem(page, 0, 0).y)
        verify(desktopY < control(window, "activityMode").mapToItem(page, 0, 0).y)
        verify(activityY >= control(window, "activityMode").mapToItem(page, 0, 0).y)
    }
    function test_singleScreenHidesScreenPlacement(): void {
        const window = createTemporaryObject(singleScreenWindowFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const page = control(window, "settingsDockPage")
        const row = control(window, "screenPlacementRow")
        const selection = control(window, "screenSelection")
        const separator = control(window, "screenPlacementSeparator")
        compare(page.screenPlacementVisible, false)
        compare(row.visible, false)
        compare(selection.visible, false)
        compare(separator.visible, false)
        // A second screen brings the selector and its list back.
        window.screens = [{name: "DP-1", model: "Internal panel"},
            {name: "HDMI-A-1", model: "External panel"}]
        tryCompare(page, "screenPlacementVisible", true)
        tryCompare(row, "visible", true)
        view.settings.screenMode = "selected"
        tryCompare(selection, "visible", true)
        // A disconnected saved screen keeps the fallback explanation visible.
        view.settings.selectedScreens = ["HDMI-A-1"]
        window.screens = [{name: "DP-1", model: "Internal panel"}]
        tryCompare(page, "screenPlacementVisible", true)
        tryCompare(row, "visible", true)
        verify(findChild(page, "screenMissing-HDMI-A-1") !== null)
    }
    function test_pageContentReservesScrollBarGutter(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        window.height = window.minimumHeight
        const scroll = control(window, "settingsDockScroll")
        const viewport = control(window, "settingsDockViewport")
        const page = control(window, "settingsDockPage")
        const bar = control(window, "settingsDockScrollBar")
        tryVerify(function() { return scroll.rightPadding > 0 })
        compare(scroll.rightPadding,
            bar.width + Kirigami.Units.smallSpacing * 2)
        verify(bar.background === null)
        compare(bar.opacity, 1)
        verify(bar.contentItem.visible)
        verify(bar.x >= viewport.width)
        compare(bar.y, 0)
        fuzzyCompare(bar.height, scroll.height, 1)
        compare(viewport.width, scroll.availableWidth)
        verify(viewport.width < scroll.width)
        compare(page.width, viewport.width)
    }
    // The note names the sources that answered instead of promising all three.
    function test_updateSourcesNoteNamesDetectedSources(): void {
        const window = createTemporaryObject(updateNoteFixture, test)
        window.open()
        const note = findChild(window, "updateBadgeSourcesNote")
        verify(note)
        compare(note.visible, true)
        compare(note.text, "Updates from dnf5 · Flatpak · firmware")
        window.updates.availableSources = ["system"]
        tryCompare(note, "text", "Updates from dnf5")
        window.updates.backendName = ""
        tryCompare(note, "text", "Updates from system packages")
        window.updates.availableSources = []
        compare(note.visible, false)
    }

    function test_updateSourcesNoteHiddenWithoutSources(): void {
        const window = createTemporaryObject(noUpdateSourcesFixture, test)
        window.open()
        const note = findChild(window, "updateBadgeSourcesNote")
        verify(note)
        compare(note.visible, false)
        compare(note.text, "")
    }

    function test_languageSelectorEditsTheDraftAndRespectsCancel(): void {
        const window = openWindow()
        // Simulate a Qt 6 C++ QVariantList sequence where Array.isArray() is false.
        window.settings.availableLanguages = {
            length: 3,
            0: {code: "de", label: "Deutsch"},
            1: {code: "es", label: "Español (Latam)"},
            2: {code: "pt_BR", label: "Português (Brasil)"}
        }
        window.settings.activeLanguage = "es"
        const view = control(window, "dockSettingsView")
        const selector = control(window, "languageModeSelector")
        const note = control(window, "languageModeNote")
        verify(selector !== null && note !== null)
        compare(selector.currentIndex, 0)
        compare(selector.count, 5)
        compare(note.visible, true)
        selector.activated(3)
        compare(view.settings.languageMode, "es")
        compare(window.settings.languageMode, "auto")
        compare(note.visible, false)
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.languageMode, "es")
        selector.activated(1)
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.languageMode, "es")
    }

    function test_applyAcceptCloseAndKeyboard(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        const apply = control(window, "applyDockSettings")
        const toggle = control(window, "zoomScale")
        verify(!apply.enabled)
        toggle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Home)
        compare(view.settings.magnificationEnabled, false)
        compare(window.settings.magnificationEnabled, true)
        verify(window.hasPendingChanges)
        verify(apply.enabled)
        mouseClick(apply)
        compare(window.settings.magnificationEnabled, false)
        verify(window.visible)
        verify(!apply.enabled)
        mouseClick(control(window, "bounceEnabled"))
        mouseClick(control(window, "closeDockSettings"))
        tryCompare(window, "visible", false)
        compare(window.settings.bounceEnabled, true)
        window.open()
        verify(waitForRendering(window.contentItem))
        compare(view.settings.bounceEnabled, true)
        compare(view.settings.magnificationEnabled, false)
        toggle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(window.settings.magnificationEnabled, false)
        const accept = control(window, "acceptDockSettings")
        accept.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        tryCompare(window, "visible", false)
        compare(window.settings.magnificationEnabled, true)
        window.open()
        verify(waitForRendering(window.contentItem))
        toggle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Home)
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.magnificationEnabled, true)
    }
    function test_appearancePreviewIsLiveUntilApplyOrClose(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        const size = control(window, "iconSize")
        const baseIcon = window.settings.metrics.iconSize
        compare(window.settings.sizePercent, 100)
        compare(window.settings.iconSize, Math.round(baseIcon))
        compare(window.settings.appearancePreviewActive, true)
        size.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_End)
        compare(view.settings.sizePercent, 150)
        compare(window.settings.sizePercent, 100)
        compare(window.settings.effectiveSizePercent, 150)
        compare(window.settings.iconSize, Math.round(baseIcon * 1.5))
        compare(JSON.stringify(window.settings.snapshot()).indexOf("previewSizePercent"), -1)
        // Escape discards the draft and the dock returns to the committed size.
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.appearancePreviewActive, false)
        compare(window.settings.sizePercent, 100)
        compare(window.settings.iconSize, Math.round(baseIcon))

        window.open()
        verify(waitForRendering(window.contentItem))
        const zoom = control(window, "zoomScale")
        compare(window.settings.maximumIconScale, 2)
        zoom.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Home)
        compare(window.settings.maximumIconScale, 2)
        compare(window.settings.effectiveMaximumIconScale, 1)
        compare(window.settings.effectiveMagnificationEnabled, false)
        keyClick(Qt.Key_End)
        compare(window.settings.maximumIconScale, 2)
        compare(window.settings.effectiveMaximumIconScale, 3)
        compare(window.settings.effectiveMagnificationEnabled, true)
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.maximumIconScale, 3)
        compare(window.settings.effectiveMaximumIconScale, 3)
        mouseClick(control(window, "closeDockSettings"))
        tryCompare(window, "visible", false)
        compare(window.settings.maximumIconScale, 3)
        compare(window.settings.effectiveMaximumIconScale, 3)
    }
    function test_topPanelSwitchAppliesOrDiscards(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        const toggle = control(window, "topBarEnabled")
        compare(toggle.checked, false)
        ensureVisible(window, toggle)
        mouseClick(toggle)
        compare(view.settings.topBarEnabled, true)
        compare(window.settings.topBarEnabled, false)
        verify(window.hasPendingChanges)
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarEnabled, true)
        verify(window.visible)
        // Close discards a later draft change.
        mouseClick(toggle)
        compare(view.settings.topBarEnabled, false)
        mouseClick(control(window, "closeDockSettings"))
        tryCompare(window, "visible", false)
        compare(window.settings.topBarEnabled, true)
        window.open()
        verify(waitForRendering(window.contentItem))
        compare(view.settings.topBarEnabled, true)
        // Escape discards it too.
        const reopened = control(window, "topBarEnabled")
        mouseClick(reopened)
        compare(view.settings.topBarEnabled, false)
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.topBarEnabled, true)
    }
    function test_panelBehaviorSelectorsEditTheDraft(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        verify(waitForRendering(view))
        const visibility = control(window, "topBarVisibility")
        const opacity = control(window, "topBarOpacity")
        const overMenu = control(window, "topBarOverMenu")
        const panelScreenMode = control(window, "topBarScreenMode")
        const panelDesktopMode = control(window, "topBarDesktopMode")
        const panelActivityMode = control(window, "topBarActivityMode")
        const height = control(window, "topBarHeight")
        const iconSize = control(window, "topBarIconSize")
        const centerMode = control(window, "controlCenterMode")
        const centerCustom = control(window, "controlCenterCustom")
        const centerScale = control(window, "controlCenterScale")
        const floating = control(window, "topBarFloating")
        verify(visibility !== null && opacity !== null && floating !== null
            && height !== null && iconSize !== null && centerScale !== null
            && centerMode !== null && centerCustom !== null
            && overMenu !== null && panelScreenMode !== null
            && panelDesktopMode !== null && panelActivityMode !== null)
        compare((height as Item).Kirigami.StyleHints.tickMarkStepSize, -1)
        compare((iconSize as Item).Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(control(window, "topBarHeightValue").text, "48 px")
        compare(control(window, "topBarIconSizeValue").text, "22 px")
        for (const name of ["topBarHeight", "topBarIconSize"]) {
            const minLbl = control(window, name + "MinimumLabel")
            const recLbl = control(window, name + "NearMinimumLabel")
            const maxLbl = control(window, name + "MaximumLabel")
            verify(minLbl.visible && recLbl.visible && maxLbl.visible)
            compare(minLbl.text, "Minimum")
            compare(recLbl.text, "Recommended")
            compare(maxLbl.text, "Maximum")
            verify(minLbl.x + minLbl.width <= recLbl.x,
                name + " minimum/recommended labels must not overlap")
            verify(recLbl.x + recLbl.width <= maxLbl.x,
                name + " recommended/maximum labels must not overlap")
        }
        verify(centerMode.Accessible.name.length > 0)
        verify(centerCustom.Accessible.name.length > 0)
        verify(centerScale.Accessible.name.length > 0)
        overMenu.checked = true
        panelScreenMode.activated(2)
        panelDesktopMode.activated(1)
        panelActivityMode.activated(1)
        height.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Home)
        compare(view.settings.topBarHeight, 36)
        compare(control(window, "topBarHeightValue").text, "36 px")
        keyClick(Qt.Key_End)
        compare(view.settings.topBarHeight, 96)
        compare(control(window, "topBarHeightValue").text, "96 px")
        height.value = 64
        height.moved()
        iconSize.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Home)
        compare(view.settings.topBarIconSize, 16)
        compare(control(window, "topBarIconSizeValue").text, "16 px")
        keyClick(Qt.Key_End)
        compare(view.settings.topBarIconSize, 40)
        compare(control(window, "topBarIconSizeValue").text, "40 px")
        iconSize.value = 28
        iconSize.moved()
        compare(control(window, "topBarHeightValue").text, "64 px")
        compare(control(window, "topBarIconSizeValue").text, "28 px")
        visibility.activated(3)
        opacity.activated(0)
        floating.activated(0)
        mouseClick(control(window, "panelControlCenterTab"))
        compare(control(window, "panelSettingsTabs").currentIndex, 2)
        centerMode.activated(3)
        compare(view.settings.controlCenterMode, "large")
        compare(centerMode.enabled, true)
        centerCustom.checked = true
        compare(view.settings.controlCenterCustom, true)
        compare(centerMode.enabled, false)
        verify(centerScale.parent.visible)
        centerScale.value = 120
        centerScale.moved()
        compare(view.settings.controlCenterScale, 120)
        const scaleValue = control(window, "controlCenterScaleValue")
        verify(scaleValue !== null)
        compare(scaleValue.text, "120 %")
        verify(scaleValue.visible)
        compare(view.settings.controlCenterMode, "large")
        centerCustom.checked = false
        compare(view.settings.controlCenterCustom, false)
        compare(centerMode.enabled, true)
        verify(!centerScale.parent.visible)
        compare(view.settings.controlCenterMode, "large")
        compare(view.settings.controlCenterScale, 120)
        centerCustom.checked = true
        verify(centerScale.parent.visible)
        compare(centerScale.value, 120)
        compare(view.settings.topBarVisibility, "overlay")
        compare(view.settings.topBarOpacity, "adaptive")
        compare(view.settings.topBarFloating, "none")
        compare(view.settings.topBarOverMenu, true)
        compare(view.settings.topBarScreenMode, "selected")
        compare(view.settings.topBarDesktopMode, "selected")
        compare(view.settings.topBarActivityMode, "selected")
        compare(view.settings.topBarHeight, 64)
        compare(view.settings.topBarIconSize, 28)
        compare(view.settings.controlCenterMode, "large")
        compare(view.settings.controlCenterCustom, true)
        compare(view.settings.controlCenterScale, 120)
        compare(window.settings.topBarVisibility, "reserve")
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarVisibility, "overlay")
        compare(window.settings.topBarOpacity, "adaptive")
        compare(window.settings.topBarFloating, "none")
        compare(window.settings.topBarOverMenu, true)
        compare(window.settings.topBarScreenMode, "selected")
        compare(window.settings.topBarDesktopMode, "selected")
        compare(window.settings.topBarActivityMode, "selected")
        compare(window.settings.topBarHeight, 64)
        compare(window.settings.topBarIconSize, 28)
        compare(window.settings.controlCenterMode, "large")
        compare(window.settings.controlCenterCustom, true)
        compare(window.settings.controlCenterScale, 120)
        window.close()
    }
    function test_edgeDistanceEditsTheDraftAndPersistsOnApply(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        const margin = control(window, "dockEdgeMargin") as Item
        const marginValue = control(window, "dockEdgeMarginValue")
        const sizeSlider = control(window, "iconSize") as Item
        const zoomSlider = control(window, "zoomScale") as Item
        compare(sizeSlider.Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(zoomSlider.Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(margin.Kirigami.StyleHints.tickMarkStepSize, -1)
        compare(control(window, "iconSizeMinimumLabel").text, "Small")
        compare(control(window, "iconSizeMaximumLabel").text, "Large")
        compare(control(window, "zoomScaleMinimumLabel").text, "No")
        compare(control(window, "zoomScaleNearMinimumLabel").text, "Small")
        compare(control(window, "zoomScaleMaximumLabel").text, "Large")
        compare(window.settings.edgeMargin, 4)
        compare(window.settings.effectiveEdgeMargin, 4)
        compare(marginValue.text, "4 px")
        margin.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(view.settings.edgeMargin, 5)
        compare(window.settings.edgeMargin, 4)
        compare(window.settings.effectiveEdgeMargin, 5)
        compare(marginValue.text, "5 px")
        compare(JSON.stringify(window.settings.snapshot()).indexOf("previewEdgeMargin"), -1)
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.edgeMargin, 5)
        compare(window.settings.effectiveEdgeMargin, 5)
        margin.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(view.settings.edgeMargin, 6)
        compare(window.settings.effectiveEdgeMargin, 6)
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.edgeMargin, 5)
        compare(window.settings.effectiveEdgeMargin, 5)
    }

    function test_designSelectorUsesTheDraftAndRestoresItsChoice(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        mouseClick(control(window, "panelControlCenterTab"))
        verify(waitForRendering(view))
        const layout = control(window, "controlCenterLayout")
        const preview = control(window, "controlCenterLayoutPreview")
        verify(preview.visible)
        compare(layout.currentIndex, 0)
        layout.activated(1)
        compare(view.settings.controlCenterLayout, "split")
        compare(window.settings.controlCenterLayout, "compact")
        tryCompare(preview.Accessible, "name", "Notifications design preview")
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.controlCenterLayout, "split")
        layout.activated(0)
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.controlCenterLayout, "split")
    }

    function test_sectionSelectorsEditTheDraftAndRespectCancel(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        mouseClick(control(window, "panelSystemTrayTab"))
        const wifi = control(window, "controlCenterMode-wifi")
        const wifiHidden = control(window, "controlCenterMode-wifi-option-2")
        const wifiShown = control(window, "controlCenterMode-wifi-option-1")
        const showAll = control(window, "controlCenterShowAll")
        const notice = control(window, "controlCenterShowAllNotice")
        verify(wifi !== null && wifiHidden !== null && wifiShown !== null && showAll !== null)
        verify(notice !== null && !notice.visible)
        wifiHidden.clicked()
        showAll.checked = true
        showAll.toggled()
        verify(notice.visible)
        compare(view.settings.panelItemModes.wifi, "hidden")
        compare(window.settings.panelItemModes.wifi, undefined)
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.panelItemModes.wifi, "hidden")
        compare(window.settings.panelShowAll, true)
        wifiShown.clicked()
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.panelItemModes.wifi, "hidden")
    }

    function test_clockSelectorsAndPreviewEditTheDraft(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        mouseClick(control(window, "panelDashboardTab"))
        const time = control(window, "topBarClockTimeFormat")
        const date = control(window, "topBarClockDateFormat")
        const preview = control(window, "topBarClockPreview")
        verify(time !== null && date !== null && preview !== null)
        verify(time.Accessible.name.length > 0)
        verify(date.Accessible.name.length > 0)
        compare(time.currentIndex, 0)
        compare(date.currentIndex, 0)
        time.activated(2)
        date.activated(5)
        compare(view.settings.topBarClockTimeFormat, "24h-seconds")
        compare(view.settings.topBarClockDateFormat, "named-long")
        const sample = new Date(2026, 11, 3, 9, 8, 7)
        compare(preview.text, "Preview: " + clockFormat.clockText(sample, Qt.locale(),
            "24h-seconds", "named-long"))
        verify(preview.text.indexOf("09:08:07") >= 0)
        // The preview follows the draft, not the committed profile.
        compare(window.settings.topBarClockTimeFormat, "system")
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarClockTimeFormat, "24h-seconds")
        compare(window.settings.topBarClockDateFormat, "named-long")
        window.close()
        // Apply survives a reopen; Escape still discards a later edit.
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const reopened = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        mouseClick(control(window, "panelDashboardTab"))
        const time2 = control(window, "topBarClockTimeFormat")
        const date2 = control(window, "topBarClockDateFormat")
        const preview2 = control(window, "topBarClockPreview")
        compare(time2.currentIndex, 2)
        compare(date2.currentIndex, 5)
        compare(preview2.text, preview.text)
        // Hiding the date removes it from the preview but keeps the time.
        date2.activated(6)
        compare(reopened.settings.topBarClockDateFormat, "hidden")
        compare(preview2.text, "Preview: " + clockFormat.timeText(sample, Qt.locale(),
            "24h-seconds"))
        time2.activated(1)
        compare(reopened.settings.topBarClockTimeFormat, "24h")
        keyClick(Qt.Key_Escape)
        tryCompare(window, "visible", false)
        compare(window.settings.topBarClockTimeFormat, "24h-seconds")
    }

    function test_topPanelClockAlignmentPopupAndPillsEditDraft(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        mouseClick(control(window, "panelDashboardTab"))

        const align = control(window, "topBarClockAlignment")
        const mode = control(window, "topBarClockPopupMode")
        const cpuPill = control(window, "topBarClockShowCpuPill")
        const mediaPill = control(window, "topBarClockShowMediaPill")
        const spectrumEnabled = control(window, "topBarClockMediaSpectrumEnabled")
        const spectrumMulticolor = control(window, "topBarClockMediaSpectrumMulticolor")
        const spectrumNotice = control(window, "topBarClockMediaSpectrumNotice")
        verify(align !== null && mode !== null && cpuPill !== null && mediaPill !== null
            && spectrumEnabled !== null && spectrumMulticolor !== null
            && spectrumNotice !== null)
        compare(spectrumNotice.text,
            "The Media spectrum monitors system playback output only while the Media tab is open and playing; it never activates or records your microphone, though Plasma's tray indicator may label the process as using audio input.")

        compare(align.currentIndex, 0)
        compare(mode.currentIndex, 0)
        align.activated(1)
        mode.activated(1)
        cpuPill.toggle()
        mediaPill.toggle()
        spectrumMulticolor.toggle()
        spectrumEnabled.toggle()

        mouseClick(control(window, "panelSystemTrayTab"))
        const trayEnabled = control(window, "topBarThirdPartyTrayEnabled")
        verify(trayEnabled !== null)
        trayEnabled.toggle()
        compare(view.settings.topBarClockAlignment, "right")
        compare(view.settings.topBarClockPopupMode, "calendar")
        compare(view.settings.topBarClockShowCpuPill, false)
        compare(view.settings.topBarClockShowMediaPill, false)
        compare(view.settings.topBarClockMediaSpectrumEnabled, false)
        compare(view.settings.topBarClockMediaSpectrumMulticolor, false)
        compare(view.settings.topBarThirdPartyTrayEnabled, false)
        // Draft stays isolated until Apply.
        compare(window.settings.topBarClockAlignment, "center")
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarClockAlignment, "right")
        compare(window.settings.topBarClockPopupMode, "calendar")
        compare(window.settings.topBarClockShowCpuPill, false)
        compare(window.settings.topBarClockShowMediaPill, false)
        compare(window.settings.topBarClockMediaSpectrumEnabled, false)
        compare(window.settings.topBarClockMediaSpectrumMulticolor, false)
        compare(window.settings.topBarThirdPartyTrayEnabled, false)
    }

    function test_controlCenterControlsAreKeyboardOperableAndKeepFocus(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        mouseClick(control(window, "panelControlCenterTab"))
        const mode = control(window, "controlCenterMode")
        const custom = control(window, "controlCenterCustom")
        const scale = control(window, "controlCenterScale")
        verify(mode !== null && custom !== null && scale !== null)
        verify(mode.Accessible.name.length > 0 && custom.Accessible.name.length > 0
            && scale.Accessible.name.length > 0)
        custom.forceActiveFocus(Qt.TabFocusReason)
        compare(custom.activeFocus, true)
        keyClick(Qt.Key_Space)
        tryCompare(view.settings, "controlCenterCustom", true)
        compare(custom.activeFocus, true)
        compare(mode.enabled, false)
        verify(scale.parent.visible)
        scale.forceActiveFocus(Qt.TabFocusReason)
        compare(scale.activeFocus, true)
        keyClick(Qt.Key_End)
        tryCompare(view.settings, "controlCenterScale", 150)
        keyClick(Qt.Key_Home)
        tryCompare(view.settings, "controlCenterScale", 75)
        custom.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        tryCompare(view.settings, "controlCenterCustom", false)
        compare(custom.activeFocus, true)
        compare(mode.enabled, true)
        verify(!scale.parent.visible)
        // The selector stays focusable and is operated by its own keyboard
        // popup; choose Medium (index 2) from the default Auto (index 0).
        mode.forceActiveFocus(Qt.TabFocusReason)
        compare(mode.activeFocus, true)
        keyClick(Qt.Key_Space)
        keyClick(Qt.Key_Down)
        keyClick(Qt.Key_Down)
        keyClick(Qt.Key_Return)
        tryCompare(view.settings, "controlCenterMode", "medium")
        compare(mode.activeFocus, true)
        window.close()
    }
    function test_menuButtonApplyAndReload(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        const showText = control(window, "topBarMenuButtonShowText")
        const field = control(window, "topBarMenuButtonText")
        showText.checked = false
        tryCompare(view.settings, "topBarMenuButtonShowText", false)
        field.text = "Inicio"
        field.textEdited()
        view.settings.topBarMenuButtonIcon = "folder"
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarMenuButtonIcon, "folder")
        compare(window.settings.topBarMenuButtonShowText, false)
        compare(window.settings.topBarMenuButtonText, "Inicio")
        window.close()
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const reloaded = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        const showText2 = control(window, "topBarMenuButtonShowText")
        const field2 = control(window, "topBarMenuButtonText")
        const preview2 = control(window, "topBarMenuButtonIconPreview")
        compare(showText2.checked, false)
        compare(field2.text, "Inicio")
        compare(preview2.source, "folder")
        // Turning the switch back on after the reload exposes the retained
        // custom text.
        showText2.checked = true
        tryCompare(reloaded.settings, "topBarMenuButtonShowText", true)
        verify(control(window, "topBarMenuButtonTextRow").visible)
        compare(field2.text, "Inicio")
        window.close()
    }
    function test_menuButtonSettingsAndIconChooser(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        const choose = control(window, "topBarMenuButtonIconChoose")
        const reset = control(window, "topBarMenuButtonIconReset")
        const preview = control(window, "topBarMenuButtonIconPreview")
        const showText = control(window, "topBarMenuButtonShowText")
        const field = control(window, "topBarMenuButtonText")
        const row = control(window, "topBarMenuButtonTextRow")
        const chooser = control(window, "topBarMenuButtonIconChooser")
        verify(choose !== null && reset !== null && preview !== null
            && showText !== null && field !== null && row !== null && chooser !== null)
        verify(choose.Accessible.name.length > 0 && reset.Accessible.name.length > 0
            && showText.Accessible.name.length > 0 && field.Accessible.name.length > 0)
        compare(showText.checked, true)
        verify(row.visible)
        compare(preview.source, "start-here-kde")
        compare(preview.fallback, "start-here-kde")
        // The field is keyboard-focused; its edit signal is driven directly
        // because the offscreen QTest key-to-text helper drops letter events.
        // Empty and whitespace-only text is stored raw; the panel view applies
        // the Punchi fallback.
        field.forceActiveFocus(Qt.TabFocusReason)
        verify(field.activeFocus)
        field.text = "Hola"
        field.textEdited()
        tryCompare(view.settings, "topBarMenuButtonText", "Hola")
        field.text = ""
        field.textEdited()
        tryCompare(view.settings, "topBarMenuButtonText", "")
        field.text = "   "
        field.textEdited()
        tryCompare(view.settings, "topBarMenuButtonText", "   ")
        // Turning text off hides the field and keeps the custom text; turning
        // it on restores the field with that text and a valid focus.
        showText.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        tryCompare(view.settings, "topBarMenuButtonShowText", false)
        verify(!row.visible)
        compare(showText.activeFocus, true)
        showText.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        tryCompare(view.settings, "topBarMenuButtonShowText", true)
        verify(row.visible)
        compare(field.text, "   ")
        // The selector opens the chooser; Cancel keeps the stored icon and
        // returns focus to the selector.
        choose.forceActiveFocus(Qt.TabFocusReason)
        verify(choose.activeFocus)
        compare(choose.focusPolicy, Qt.StrongFocus)
        keyClick(Qt.Key_Space)
        const area = findChild(chooser, "iconPickerArea")
        tryCompare(area, "active", true)
        tryVerify(function() { return area.item !== null })
        const pickerWindow = area.item
        verify(waitForRendering(pickerWindow.contentItem))
        tryVerify(function() { return chooser.iconModel.loaded }, 10000)
        const grid = findChild(pickerWindow.contentItem, "iconGrid")
        chooser.iconModel.context = "Applications"
        chooser.iconModel.query = "folder"
        tryVerify(function() { return grid.count > 0 })
        grid.positionViewAtIndex(0, GridView.Beginning)
        tryVerify(function() { return grid.itemAtIndex(0) !== null })
        grabImage(pickerWindow.contentItem)
        const tile = grid.itemAtIndex(0)
        const firstChoice = String(tile.iconName)
        verify(firstChoice.length > 0)
        mouseClick(tile, 2, 2)
        compare(chooser.pickedIconName, firstChoice)
        compare(view.settings.topBarMenuButtonIcon, "start-here-kde",
            "nothing is applied before OK")
        mouseClick(findChild(pickerWindow.contentItem, "cancelIconChoice"))
        tryCompare(area, "active", false)
        compare(view.settings.topBarMenuButtonIcon, "start-here-kde",
            "Cancel keeps the old icon")
        tryCompare(choose, "activeFocus", true)
        // Choose and accept a theme icon.
        choose.forceActiveFocus(Qt.TabFocusReason)
        choose.clicked()
        tryCompare(area, "active", true)
        tryVerify(function() { return area.item !== null })
        const pickerWindow2 = area.item
        verify(waitForRendering(pickerWindow2.contentItem))
        tryVerify(function() { return chooser.iconModel.loaded }, 10000)
        const grid2 = findChild(pickerWindow2.contentItem, "iconGrid")
        chooser.iconModel.context = "Applications"
        chooser.iconModel.query = "folder"
        tryVerify(function() { return grid2.count > 0 })
        grid2.positionViewAtIndex(0, GridView.Beginning)
        tryVerify(function() { return grid2.itemAtIndex(0) !== null })
        grabImage(pickerWindow2.contentItem)
        const tile2 = grid2.itemAtIndex(0)
        mouseClick(tile2, 2, 2)
        const chosen = chooser.pickedIconName
        verify(chosen.length > 0)
        mouseClick(findChild(pickerWindow2.contentItem, "applyIconChoice"))
        tryCompare(area, "active", false)
        compare(view.settings.topBarMenuButtonIcon, chosen, "OK applies the icon")
        compare(preview.source, chosen, "the preview follows the choice")
        tryCompare(choose, "activeFocus", true)
        // Restore the default and keep an unavailable stored name intact; the
        // preview falls back to start-here-kde.
        reset.clicked()
        compare(view.settings.topBarMenuButtonIcon, "start-here-kde")
        compare(preview.source, "start-here-kde")
        view.settings.topBarMenuButtonIcon = "punchi-missing-menu-icon"
        compare(view.settings.topBarMenuButtonIcon, "punchi-missing-menu-icon")
        compare(preview.source, "punchi-missing-menu-icon")
        compare(preview.fallback, "start-here-kde")
        window.close()
    }
    function test_panelScreenFallbackKeepsUnpluggedSelectionUntilUserMovesIt(): void {
        const window = createTemporaryObject(placementWindowFixture, test)
        window.settings.topBarScreenMode = "selected"
        window.settings.topBarSelectedScreens = ["unplugged"]
        window.settings.selectedScreens = ["DP-1"]
        window.open()
        verify(waitForRendering(window.contentItem))
        mouseClick(control(window, "panelSettingsPage"))
        const view = control(window, "dockSettingsView")
        const missing = control(window, "topBarScreenMissing-unplugged")
        const fallback = control(window, "topBarScreen-DP-1")
        verify(missing !== null && fallback !== null)
        verify(missing.checked && !missing.enabled)
        verify(fallback.text.includes("Fallback"))
        verify(!fallback.checked)
        compare(view.settings.topBarSelectedScreens, ["unplugged"])
        control(window, "topBarScreen-HDMI-A-1").click()
        compare(view.settings.topBarSelectedScreens, ["HDMI-A-1"])
        compare(window.settings.topBarSelectedScreens, ["unplugged"])
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.topBarSelectedScreens, ["HDMI-A-1"])
        compare(window.settings.selectedScreens, ["DP-1"])
        window.close()
    }
    function test_panelCategoryOwnsTheOnlyTopPanelSwitch(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "generalSettingsPage"))
        compare(view.currentPage, 1)
        const general = control(window, "settingsDockGeneral")
        verify(findChild(general, "topBarEnabled") === null,
            "General must not own Show top panel")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        verify(waitForRendering(view))
        const panel = control(window, "settingsDockPanel")
        const toggle = findChild(panel, "topBarEnabled")
        verify(toggle !== null)
        view.focusFirst()
        tryCompare(toggle, "activeFocus", true)
        // Category changes keep the draft and never write the live settings.
        mouseClick(toggle)
        compare(view.settings.topBarEnabled, true)
        mouseClick(control(window, "generalSettingsPage"))
        mouseClick(control(window, "panelSettingsPage"))
        compare(findChild(panel, "topBarEnabled").checked, true)
        compare(window.settings.topBarEnabled, false)
        window.close()
    }
    function test_panelTabsSeparateTopPanelAndControlCentre(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "panelSettingsPage"))
        compare(view.currentPage, 6)
        const tabs = control(window, "panelSettingsTabs")
        const topTab = control(window, "panelTopBarTab")
        const trayTab = control(window, "panelSystemTrayTab")
        const controlTab = control(window, "panelControlCenterTab")
        const dashboardTab = control(window, "panelDashboardTab")
        const topPage = control(window, "panelTopBarTabPage")
        const trayPage = control(window, "panelSystemTrayTabPage")
        const controlPage = control(window, "panelControlCenterTabPage")
        const dashboardPage = control(window, "panelDashboardTabPage")
        verify(tabs !== null && topTab !== null && trayTab !== null && controlTab !== null
            && dashboardTab !== null && topPage !== null && trayPage !== null
            && controlPage !== null && dashboardPage !== null)
        compare(tabs.currentIndex, 0)
        verify(topPage.visible && !trayPage.visible && !controlPage.visible && !dashboardPage.visible)
        verify(control(window, "topBarCard").visible)
        verify(control(window, "topBarFloating").visible)

        // Switching to System tray shows built-in indicators and third-party tray controls together.
        mouseClick(trayTab)
        compare(tabs.currentIndex, 1)
        verify(!topPage.visible && trayPage.visible && !controlPage.visible && !dashboardPage.visible)
        verify(control(window, "trayBehaviorSettingsCard").visible)
        verify(control(window, "topBarTrayAutoHidePreview").visible)
        verify(control(window, "systemTraySettingsCard").visible)
        verify(control(window, "controlCenterShowAll").visible)
        verify(control(window, "topBarTrayAppsCard").visible)
        verify(control(window, "topBarThirdPartyTrayEnabled").visible)
        view.focusFirst()
        tryCompare(control(window, "controlCenterShowAll"), "activeFocus", true)

        // Switching to Control centre shows the Control centre card without mixing Top panel or tray controls.
        mouseClick(controlTab)
        compare(tabs.currentIndex, 2)
        verify(!topPage.visible && !trayPage.visible && controlPage.visible && !dashboardPage.visible)
        verify(control(window, "controlCenterCard").visible)
        verify(control(window, "controlCenterLayout").visible)
        view.focusFirst()
        tryCompare(control(window, "controlCenterLayout"), "activeFocus", true)

        // Switching to Clock & Dashboard tab shows clock, standby pills, weather, power-profile and media controls.
        mouseClick(dashboardTab)
        compare(tabs.currentIndex, 3)
        verify(!topPage.visible && !trayPage.visible && !controlPage.visible && dashboardPage.visible)
        verify(control(window, "clockSettingsCard").visible)
        verify(control(window, "dashboardSettingsCard").visible)
        view.focusFirst()
        tryCompare(control(window, "topBarClockTimeFormat"), "activeFocus", true)
        const weatherPill = control(window, "topBarClockShowWeatherPill")
        const cpuPill = control(window, "topBarClockShowCpuPill")
        const mediaPill = control(window, "topBarClockShowMediaPill")
        const weatherUnit = control(window, "topBarWeatherUnit")
        const colorEnabled = control(window, "dashboardPowerProfileColorEnabled")
        const saverColorSwatch = control(window, "dashboardPowerSaverColorSwatch")
        const saverColorClear = control(window, "dashboardPowerSaverColorClear")
        const perfColorSwatch = control(window, "dashboardPerformanceColorSwatch")
        const mediaArtworkStyle = control(window, "dashboardMediaArtworkStyle")
        verify(weatherPill !== null && cpuPill !== null && mediaPill !== null
            && weatherUnit !== null && colorEnabled !== null
            && saverColorSwatch !== null && saverColorClear !== null
            && perfColorSwatch !== null && mediaArtworkStyle !== null)
        verify(saverColorClear.visible)
        weatherPill.toggle()
        weatherUnit.activated(1)
        saverColorClear.clicked()
        mediaArtworkStyle.activated(1)
        compare(view.settings.topBarClockShowWeatherPill, true)
        compare(view.settings.topBarWeatherUnit, "celsius")
        compare(view.settings.topBarPowerSaverColor, "normal")
        verify(!saverColorClear.visible)
        compare(view.settings.topBarClockMediaArtworkStyle, "cassette")
        view.settings.topBarPowerSaverColor = "#12ab34"
        tryCompare(saverColorClear, "visible", true)
        compare(view.settings.topBarPowerSaverColor, "#12ab34")

        // Keyboard Left arrow steps back through Control centre and System tray to Top panel.
        dashboardTab.forceActiveFocus(Qt.TabFocusReason)
        verify(dashboardTab.activeFocus)
        keyClick(Qt.Key_Left)
        compare(tabs.currentIndex, 2)
        controlTab.forceActiveFocus(Qt.TabFocusReason)
        verify(controlTab.activeFocus)
        keyClick(Qt.Key_Left)
        compare(tabs.currentIndex, 1)
        trayTab.forceActiveFocus(Qt.TabFocusReason)
        verify(trayTab.activeFocus)
        keyClick(Qt.Key_Left)
        compare(tabs.currentIndex, 0)
        verify(topPage.visible && !trayPage.visible && !controlPage.visible && !dashboardPage.visible)
        window.close()
    }
    function test_resetPendingAndReopen(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        window.settings.sizePercent = 150
        window.settings.panelMode = "desktop"
        window.settings.pinnedIds = ["files", "browser"]
        compare(view.settings.sizePercent, 150)
        mouseClick(control(window, "resetDockSettings"))
        compare(view.settings.sizePercent, 100)
        compare(view.settings.pinnedIds.length, 11)
        compare(view.settings.pinnedIds[2], "item:folder:home")
        compare(view.settings.pinnedIds[9], "item:downloads")
        compare(view.settings.pinnedIds[10], "item:trash")
        compare(window.settings.sizePercent, 150)
        compare(window.settings.pinnedIds.length, 2)
        // A repeated Configure action raises the existing editor without losing edits.
        window.open()
        compare(view.settings.sizePercent, 100)
        verify(window.hasPendingChanges)
        window.close()
        window.open()
        verify(waitForRendering(window.contentItem))
        compare(view.settings.sizePercent, 150)
        compare(view.settings.pinnedIds.length, 2)
        verify(!window.hasPendingChanges)
        mouseClick(control(window, "resetDockSettings"))
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.sizePercent, 100)
        compare(window.settings.panelMode, "reserve")
        compare(window.settings.pinnedIds.length, 11)
        compare(window.settings.pinnedIds[2], "item:folder:home")
        compare(window.settings.pinnedIds[9], "item:downloads")
        compare(window.settings.pinnedIds[10], "item:trash")
        window.close()
    }
    function test_externalChangesAndLivePinnedConsumer(): void {
        const editor = createTemporaryObject(serviceFixture, test)
        const pins = createTemporaryObject(pinsFixture, test)
        pins.pinnedIds = Qt.binding(() => editor.settings.pinnedIds)
        editor.begin()
        editor.draft.sizePercent = 125
        editor.draft.pinnedIds = ["files"]
        compare(pins.count, 8)
        editor.settings.panelMode = "desktop"
        compare(editor.draft.panelMode, "dodge-windows")
        compare(editor.draft.sizePercent, 125)
        editor.settings.menuShowDockButton = false
        compare(editor.draft.menuShowDockButton, false)
        editor.apply()
        compare(editor.settings.sizePercent, 125)
        compare(editor.settings.panelMode, "dodge-windows")
        compare(pins.count, 1)
        verify(!editor.dirty)
        editor.draft.sizePercent = 140
        editor.settings.sizePercent = 150
        compare(editor.draft.sizePercent, 140)
        editor.settings.bounceEnabled = false
        editor.apply()
        compare(editor.settings.sizePercent, 140)
        compare(editor.settings.bounceEnabled, false)
        editor.draft.maximumIconScale = 3
        editor.settings.maximumIconScale = 3
        verify(!editor.dirty)
        editor.draft.pinnedIds = []
        editor.cancel()
        compare(pins.count, 1)
        compare(editor.draft.pinnedIds.length, 1)
        verify(!editor.dirty)
    }
    function test_autostartToggleDraftApplyAndClose(): void {
        const window = openWindow()
        const service = findChild(window, "autostartService")
        verify(service !== null)
        const toggle = control(window, "startWithPlasma")
        verify(toggle.enabled)
        verify(!toggle.checked)
        mouseClick(toggle)
        verify(toggle.checked)
        verify(service.dirty)
        verify(window.hasPendingChanges)
        // Close must discard the draft without changing the committed state.
        mouseClick(control(window, "closeDockSettings"))
        tryCompare(window, "visible", false)
        window.open()
        verify(waitForRendering(window.contentItem))
        verify(!toggle.checked)
        verify(!window.hasPendingChanges)
        verify(!service.enabled)
        mouseClick(toggle)
        mouseClick(control(window, "applyDockSettings"))
        verify(service.enabled)
        verify(!window.hasPendingChanges)
        mouseClick(toggle)
        mouseClick(control(window, "applyDockSettings"))
        verify(!service.enabled)
        verify(!window.hasPendingChanges)
        window.close()
    }
    function test_trialStartupToggleIsUnavailable(): void {
        const window = openWindow()
        const service = findChild(window, "autostartService")
        verify(service !== null)
        service.trial = true
        const toggle = control(window, "startWithPlasma")
        tryCompare(toggle, "enabled", false)
        const note = findChild(window, "startupTrialNote")
        verify(note !== null)
        verify(note.visible)
        verify(note.text.length > 0)
        service.trial = false
        tryCompare(toggle, "enabled", true)
        verify(!note.visible)
        window.close()
    }
    function test_recentApplicationsSettings(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const toggle = control(window, "recentApplicationsEnabled")
        const count = control(window, "recentApplicationsCount")
        verify(toggle.checked)
        compare(count.value, 5)
        verify(count.enabled)
        count.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Up)
        compare(view.settings.recentApplicationsCount, 6)
        mouseClick(toggle)
        verify(!toggle.checked)
        verify(!view.settings.recentApplicationsEnabled)
        verify(!count.enabled)
        verify(window.hasPendingChanges)
        mouseClick(control(window, "applyDockSettings"))
        verify(!window.settings.recentApplicationsEnabled)
        verify(!window.hasPendingChanges)
        window.close()
    }
    function test_recentApplicationsPresentationSettings(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        showDockPage(window)
        const presentation = control(window, "recentApplicationsPresentation")
        const containerView = control(window, "recentApplicationsContainerLayout")
        const toggle = control(window, "recentApplicationsEnabled")
        // The container is the first-run presentation with the flat list view.
        compare(presentation.currentIndex, 1)
        verify(presentation.enabled)
        compare(containerView.currentIndex, 1)
        verify(containerView.enabled)
        // Choosing Icons stores the value and leaves the container view inert.
        presentation.currentIndex = 0
        presentation.activated(0)
        compare(view.settings.recentApplicationsPresentation, "icons")
        verify(!containerView.enabled)
        verify(window.hasPendingChanges)
        presentation.currentIndex = 1
        presentation.activated(1)
        compare(view.settings.recentApplicationsPresentation, "container")
        verify(containerView.enabled)
        containerView.currentIndex = 3
        containerView.activated(3)
        compare(view.settings.recentApplicationsContainerLayout, "fan")
        // Hiding the list disables both selectors; its own switch stays usable.
        mouseClick(toggle)
        verify(!toggle.checked)
        verify(!presentation.enabled)
        verify(!containerView.enabled)
        verify(toggle.enabled)
        mouseClick(control(window, "applyDockSettings"))
        verify(!window.settings.recentApplicationsEnabled)
        compare(window.settings.recentApplicationsPresentation, "container")
        compare(window.settings.recentApplicationsContainerLayout, "fan")
        window.close()
    }
    function test_containerViewFollowsTheEdge(): void {
        const window = createTemporaryObject(fixture, test)
        // A side dock cannot unfold the arc: the stored fan stays selected in
        // the profile and the control presents Grid instead.
        window.settings.recentApplicationsContainerLayout = "fan"
        window.settings.dockEdge = "left"
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const containerView = control(window, "recentApplicationsContainerLayout")
        tryCompare(containerView, "count", 3)
        compare(containerView.currentIndex, 0)
        compare(view.settings.recentApplicationsContainerLayout, "fan")
        window.close()
    }
    function test_hiddenRecentApplicationsCanBeShownAgain(): void {
        const window = createTemporaryObject(hiddenRecentFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const toggle = control(window, "recentApplicationsEnabled")
        const count = control(window, "recentApplicationsCount")
        const note = control(window, "recentApplicationsUnavailableNote")
        // Hiding the list must never disable its own switch.
        verify(toggle.enabled)
        verify(!toggle.checked)
        verify(!count.enabled)
        // KDE still records history, so its note stays hidden.
        verify(!note.visible)
        ensureVisible(window, toggle)
        mouseClick(toggle)
        verify(toggle.checked)
        verify(view.settings.recentApplicationsEnabled)
        verify(count.enabled)
        mouseClick(toggle)
        verify(!toggle.checked)
        verify(toggle.enabled)
        window.close()
    }
    function test_recentApplicationsWithoutKdeTracking(): void {
        const window = createTemporaryObject(untrackedRecentFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        view.currentPage = 8
        const toggle = control(window, "recentApplicationsEnabled")
        const count = control(window, "recentApplicationsCount")
        const note = control(window, "recentApplicationsUnavailableNote")
        // KDE's own preference never disables the dock's switches; it only
        // explains why the list stays empty.
        verify(toggle.enabled)
        verify(toggle.checked)
        verify(count.enabled)
        verify(note.visible)
        verify(note.text.length > 0)
        const kdeRow = control(window, "recentApplicationsKdeRow")
        const kdeButton = control(window, "recentApplicationsKdeSettings")
        verify(kdeRow.visible)
        verify(kdeButton.enabled)
        ensureVisible(window, kdeButton)
        mouseClick(kdeButton)
        compare(window.trackingCalls, 1)
        window.close()
    }
    function test_recentApplicationsWithKdeTracking(): void {
        const window = createTemporaryObject(trackedRecentFixture, test)
        window.open()
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        control(window, "dockSettingsView").currentPage = 8
        const toggle = control(window, "recentApplicationsEnabled")
        const count = control(window, "recentApplicationsCount")
        const note = control(window, "recentApplicationsUnavailableNote")
        verify(toggle.enabled)
        verify(count.enabled)
        verify(!note.visible)
        const tracking = control(window, "recentApplicationsTracking")
        verify(tracking.checked)
        const service = window.recentApplications
        ensureVisible(window, tracking)
        mouseClick(tracking)
        compare(service.trackingRequests.length, 1)
        compare(service.trackingRequests[0], false)
        verify(!tracking.checked)
        service.trackingEnabled = true
        tryCompare(tracking, "checked", true)
        window.close()
    }
    function test_sidebarAndFooterGeometry(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        const sidebar = control(window, "settingsSidebar")
        const divider = control(window, "settingsSidebarDivider")
        const main = control(window, "settingsMainContent")
        compare(sidebar.width, Kirigami.Units.gridUnit * 12)
        verify(sidebar.background.radius > 0,
            "the sidebar panel keeps the rounded settings surface")
        verify(sidebar.x + sidebar.width <= divider.x)
        verify(divider.x + divider.width <= main.x)
        verify(sidebar.x + sidebar.width <= main.x)
        verify(main.width > sidebar.width * 2)
        mouseClick(control(window, "itemsSettingsPage"))
        compare(view.currentPage, 0)
        const add = control(window, "addDockItem")
        compare(add.text, "Add Item")
        compare(add.icon.name, "list-add")
        const addPosition = add.mapToItem(view, 0, 0)
        const mainPosition = main.mapToItem(view, 0, 0)
        verify(Math.abs(addPosition.x - mainPosition.x) <= 1)
        const reset = control(window, "resetDockSettings")
        const apply = control(window, "applyDockSettings")
        const accept = control(window, "acceptDockSettings")
        const close = control(window, "closeDockSettings")
        const resetPosition = reset.mapToItem(view, 0, 0)
        verify(Math.abs(resetPosition.x - mainPosition.x) <= 1)
        verify(resetPosition.y > addPosition.y)
        verify(apply.x < accept.x && accept.x < close.x)
        verify(close.mapToItem(view, close.width, 0).x <= view.width)
        window.width = window.minimumWidth
        verify(waitForRendering(window.contentItem))
        verify(close.mapToItem(view, close.width, 0).x <= view.width)
        mouseClick(control(window, "dockSettingsPage"))
        compare(view.currentPage, 8)
        tryCompare(control(window, "visibilityMode"), "activeFocus", true)
        window.close()
    }
    function test_applicationRowSuppressesHoverWhenSelectionIsActive(): void {
        const row = createTemporaryObject(applicationRowFixture, test)
        verify(row !== null)
        verify(row.hoverEnabled)
        row.selectionActive = true
        verify(!row.hoverEnabled)
    }
    function test_reorderButtonsPendingApplyAndDiscard(): void {
        const window = createTemporaryObject(populatedWindowFixture, test)
        window.open()
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "itemsSettingsPage"))
        const list = control(window, "settingsDockItems")
        const up = control(window, "moveDockItemUp")
        const down = control(window, "moveDockItemDown")
        const pins = createTemporaryObject(pinsFixture, test)
        pins.pinnedIds = Qt.binding(() => window.settings.pinnedIds)
        verify(!up.enabled)
        verify(!down.enabled)
        compare(list.currentIndex, -1)
        const files = control(window, "configuredItem-files")
        mouseClick(files)
        verify(down.enabled)
        verify(!control(window, "configuredItem-terminal").hoverEnabled)
        mouseClick(down)
        compare(view.settings.pinnedIds[1], "files")
        compare(list.currentIndex, 1)
        verify(files.highlighted)
        compare(pins.get(0).appId, "files")
        up.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        compare(view.settings.pinnedIds[0], "files")
        verify(!up.enabled)
        verify(!window.hasPendingChanges)
        list.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Down)
        compare(list.currentIndex, 1)
        mouseClick(up)
        compare(view.settings.pinnedIds[0], "terminal")
        mouseClick(control(window, "applyDockSettings"))
        compare(pins.get(0).appId, "terminal")
        verify(window.visible)
        verify(!window.hasPendingChanges)
        for (let step = 0; step < 7; ++step) mouseClick(down)
        compare(view.settings.pinnedIds[7], "terminal")
        compare(list.currentIndex, 7)
        verify(!down.enabled)
        mouseClick(control(window, "closeDockSettings"))
        window.open()
        verify(waitForRendering(window.contentItem))
        compare(view.settings.pinnedIds[0], "terminal")
        compare(pins.get(0).appId, "terminal")
        window.close()
    }
    function test_removeDockItemIsPendingUntilApplyAndRestoresOnClose(): void {
        const window = createTemporaryObject(itemManagementWindowFixture, test)
        window.open()
        verify(waitForRendering(window.contentItem))
        mouseClick(control(window, "itemsSettingsPage"))
        const view = control(window, "dockSettingsView")
        const list = control(window, "settingsDockItems")
        list.positionViewAtIndex(list.count - 1, ListView.Contain)
        verify(waitForRendering(list))
        mouseClick(control(window, "configuredItem-item:trash"))
        compare(list.currentIndex, list.count - 1)
        mouseClick(control(window, "removeDockItem"))
        compare(view.settings.pinnedIds.indexOf("item:trash"), -1)
        verify(window.settings.pinnedIds.indexOf("item:trash") >= 0)
        verify(window.hasPendingChanges)
        mouseClick(control(window, "closeDockSettings"))
        window.open()
        verify(waitForRendering(window.contentItem))
        verify(view.settings.pinnedIds.indexOf("item:trash") >= 0)
        verify(!window.hasPendingChanges)
        mouseClick(control(window, "itemsSettingsPage"))
        list.positionViewAtIndex(list.count - 1, ListView.Contain)
        verify(waitForRendering(list))
        mouseClick(control(window, "configuredItem-item:trash"))
        mouseClick(control(window, "removeDockItem"))
        mouseClick(control(window, "applyDockSettings"))
        compare(window.settings.pinnedIds.indexOf("item:trash"), -1)

        mouseClick(control(window, "addDockItem"))
        let page = findChild(view, "addDockItemPage")
        verify(page !== null)
        tryCompare(view, "addingItem", true)
        page.itemType = "container"
        page.containerPath = "/tmp/punchi-pending-container"
        page.containerLayout = "detail"
        // The type switch re-lays out the editor; render it before clicking the
        // header action so the control positions are current.
        grabImage(page)
        mouseClick(findChild(page, "confirmAddItem"))
        tryCompare(view, "addingItem", false)
        const addedContainer = view.settings.pinnedIds.find(id => id.indexOf("item:folder:") === 0
            && id !== "item:folder:home")
        verify(addedContainer.length > 0)
        compare(view.settings.container(addedContainer).layout, "detail")
        compare(window.settings.containers.length, 2,
            "the container remains in the settings draft until Apply")
        mouseClick(control(window, "closeDockSettings"))
        window.open()
        verify(waitForRendering(window.contentItem))
        verify(!view.settings.pinnedIds.some(id => id.indexOf("item:folder:") === 0
            && id !== "item:folder:home"))

        mouseClick(control(window, "itemsSettingsPage"))
        mouseClick(control(window, "addDockItem"))
        page = findChild(view, "addDockItemPage")
        verify(page !== null)
        tryCompare(view, "addingItem", true)
        page.itemType = "trash"
        verify(findChild(page, "confirmAddItem").enabled)
        mouseClick(findChild(page, "confirmAddItem"))
        tryCompare(view, "addingItem", false)
        verify(view.settings.pinnedIds.indexOf("item:trash") >= 0)
        compare(window.settings.pinnedIds.indexOf("item:trash"), -1)
        mouseClick(control(window, "applyDockSettings"))
        verify(window.settings.pinnedIds.indexOf("item:trash") >= 0)
        window.close()
    }
    function test_itemDetailsFollowSelectionAndReflow(): void {
        const window = createTemporaryObject(itemManagementWindowFixture, test)
        window.open()
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "itemsSettingsPage"))
        const panel = control(window, "dockItemDetails")
        const list = control(window, "settingsDockItems")
        const title = control(window, "itemDetailsTitle")
        const type = control(window, "itemDetailsType")
        // The default window is capped by the test screen width; request the
        // wide layout explicitly before checking the side-by-side composition.
        window.width = Kirigami.Units.gridUnit * 54
        verify(waitForRendering(window.contentItem))
        verify(control(window, "itemDetailsNote").visible)
        verify(!title.visible)
        verify(!type.visible)
        compare(list.currentIndex, -1)
        verify(panel.mapToItem(view, 0, 0).x > list.mapToItem(view, 0, 0).x)
        verify(panel.width > list.width)

        mouseClick(control(window, "configuredItem-files"))
        tryCompare(title, "text", "Files")
        compare(type.text, "Application")
        verify(!control(window, "itemDetailsNote").visible)

        list.positionViewAtIndex(list.count - 1, ListView.Contain)
        verify(waitForRendering(list))
        mouseClick(control(window, "configuredItem-item:trash"))
        tryCompare(title, "text", "Trash")
        compare(type.text, "Trash")
        verify(!control(window, "containerFolderPath").visible)

        list.positionViewAtIndex(list.count - 2, ListView.Contain)
        verify(waitForRendering(list))
        mouseClick(control(window, "configuredItem-item:downloads"))
        tryCompare(title, "text", "Downloads")
        compare(type.text, "Folder")
        verify(control(window, "containerFolderPath").visible)
        verify(control(window, "folderViewSetting").visible)
        verify(control(window, "containerFolderPath").mapToItem(panel, 0, 0).x >= 0)
        const chooseFolder = control(window, "containerChooseFolder")
        const folderView = control(window, "folderViewSetting")
        compare(chooseFolder.width, folderView.width)
        verify(Math.abs(chooseFolder.mapToItem(panel, 0, 0).x
            - folderView.mapToItem(panel, 0, 0).x) <= 1)
        mouseClick(control(window, "configureDockItem"))
        tryCompare(control(window, "folderViewSetting"), "activeFocus", true)

        window.width = window.minimumWidth
        tryVerify(function() {
            return panel.mapToItem(view, 0, 0).y > list.mapToItem(view, 0, 0).y
        })
        window.close()
    }
    function test_sidebarCategoriesPlaceIconBeforeLabel(): void {
        const window = openWindow()
        for (const name of ["itemsSettingsPage", "generalSettingsPage", "dockSettingsPage", "popupSettingsPage", "panelSettingsPage", "aboutSettingsPage"]) {
            const button = control(window, name)
            const icon = findChild(button, "categoryIcon")
            const label = findChild(button, "categoryLabel")
            verify(icon !== null && label !== null, name)
            verify(!button.hoverEnabled, name)
            const cursor = findChild(button, "categoryCursor")
            verify(cursor !== null, name)
            compare(cursor.cursorShape, Qt.PointingHandCursor)
            mouseMove(button)
            tryCompare(cursor, "hovered", true)
            verify(icon.width >= Kirigami.Units.iconSizes.smallMedium)
            verify(icon.mapToItem(button, icon.width, 0).x
                <= label.mapToItem(button, 0, 0).x)
            compare(label.text, button.text)
            compare(label.horizontalAlignment, Text.AlignLeft)
        }
        window.close()
    }
    function test_popupSettingsPageOwnsPopupPresentation(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "popupSettingsPage"))
        compare(view.currentPage, 2)
        const popups = control(window, "settingsDockPopups")
        tryCompare(popups, "visible", true)
        const general = control(window, "settingsDockGeneral")
        for (const name of ["popupScale", "popupHeight", "popupIconSize", "popupListIconSize", "popupFanIconSize"]) {
            verify(findChild(popups, name) !== null, name)
            verify(findChild(general, name) === null, "General must not own " + name)
        }
        const scale = control(window, "popupScale")
        tryCompare(scale, "visible", true)
        view.focusFirst()
        tryCompare(scale, "activeFocus", true)
        // The moved slider keeps writing the pending profile, not the live one.
        scale.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_End)
        compare(view.settings.popupScale, 1.3)
        compare(window.settings.popupScale, 1)
        window.close()
    }
    function test_popupIconSizeSlidersArePerPresentation(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "popupSettingsPage"))
        compare(view.currentPage, 2)
        const expected = {
            popupIconSize: [24, 96, 48],
            popupListIconSize: [24, 64, 32],
            popupFanIconSize: [24, 56, 48]
        }
        for (const name in expected) {
            const slider = control(window, name)
            compare(slider.from, expected[name][0], name)
            compare(slider.to, expected[name][1], name)
            compare(slider.stepSize, 2, name)
            compare(slider.value, expected[name][2], name)
            const readout = control(window, name + "Value")
            compare(readout.text, expected[name][2] + " px", name)
            compare(control(window, name + "MinimumLabel").text, "24 px", name)
            compare(control(window, name + "MaximumLabel").text, expected[name][1] + " px", name)
        }
        const fan = control(window, "popupFanIconSize")
        fan.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_End)
        compare(view.settings.popupFanIconSize, 56)
        compare(view.settings.popupIconSize, 0)
        compare(view.settings.popupListIconSize, 0)
        compare(control(window, "popupFanIconSizeValue").text, "56 px")
        compare(window.settings.popupFanIconSize, 0)
        // A stored size the slider can show drives the readout, and the arrow
        // keys keep moving in the same even step.
        view.settings.popupListIconSize = 40
        const list = control(window, "popupListIconSize")
        compare(list.value, 40)
        compare(control(window, "popupListIconSizeValue").text, "40 px")
        list.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(view.settings.popupListIconSize, 42)
        compare(control(window, "popupListIconSizeValue").text, "42 px")
        window.close()
    }
    function test_popupFanCardShapesThePendingFan(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "popupSettingsPage"))
        const limit = control(window, "popupFanRowLimit")
        limit.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_End)
        compare(view.settings.popupFanRowLimit, 12)
        compare(control(window, "popupFanRowLimitValue").text, "12")
        const angle = control(window, "popupFanRowAngle")
        angle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(view.settings.popupFanRowAngle, 1.4)
        keyClick(Qt.Key_Home)
        compare(view.settings.popupFanRowAngle, -3)
        // The middle of the slider is exactly straight.
        view.settings.popupFanRowAngle = -0.1
        keyClick(Qt.Key_Right)
        compare(view.settings.popupFanRowAngle, 0)
        verify(Object.is(view.settings.popupFanRowAngle, 0), "never a negative zero")
        compare(control(window, "popupFanRowAngleNearMinimumLabel").text, "Straight")
        const speed = control(window, "popupFanSpeedPercent")
        speed.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Right)
        compare(view.settings.popupFanSpeedPercent, 110)
        compare(control(window, "popupFanSpeedPercentValue").text, "110 %")
        // Nothing reaches the live dock before Apply.
        compare(window.settings.popupFanSpeedPercent, 100)
        compare(window.settings.popupFanRowLimit, 6)
        compare(window.settings.popupFanRowAngle, 1.3)
        window.close()
    }
    function test_popupSettingsVariantStripDefaultsAndHints(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "popupSettingsPage"))
        const strip = control(window, "popupVariantStrip")
        compare(strip.activeModes, "")
        for (const mode of ["grid", "list", "detail", "fan"]) {
            const tile = control(window, "popupVariant_" + mode)
            compare(tile.activeState, "neutral", mode)
            compare(tile.activeFocusOnTab, false, mode)
        }
        // Popup size and height now expose percentage readouts.
        compare(control(window, "popupScaleValue").text, "100 %")
        compare(control(window, "popupHeightValue").text, "80 %")
        // Curve angle distinguishes its 1.3° default marker and Recommended label
        // from Straight (0°), and Maximum items exposes its own default marker at 6.
        verify(control(window, "popupFanRowAngleDefaultMarker").visible)
        compare(control(window, "popupFanRowAngleDefaultLabel").text, "Recommended")
        verify(control(window, "popupFanRowLimitDefaultMarker").visible)
        compare(control(window, "popupFanRowLimitDefaultLabel").text, "Recommended")
        const angle = control(window, "popupFanRowAngle")
        angle.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(strip, "activeModes", "fan")
        const straightLabel = control(window, "popupFanRowAngleNearMinimumLabel")
        ensureVisible(window, straightLabel)
        mouseClick(straightLabel)
        compare(view.settings.popupFanRowAngle, 0)
        verify(Object.is(view.settings.popupFanRowAngle, 0))
        const undoAngle = control(window, "popupFanRowAngleResetButton")
        tryCompare(undoAngle, "visible", true)
        ensureVisible(window, undoAngle)
        mouseClick(undoAngle)
        compare(view.settings.popupFanRowAngle, 1.3)
        // Focusing popupScale highlights the three balloon presentations only.
        control(window, "popupScale").forceActiveFocus(Qt.TabFocusReason)
        tryCompare(strip, "activeModes", "grid,list,detail")
        // Focusing popupIconSize highlights grid; popupListIconSize highlights list & detail.
        control(window, "popupIconSize").forceActiveFocus(Qt.TabFocusReason)
        tryCompare(strip, "activeModes", "grid")
        control(window, "popupListIconSize").forceActiveFocus(Qt.TabFocusReason)
        tryCompare(strip, "activeModes", "list,detail")
        // Disabled animation speed explains why when reduced motion is enabled.
        view.settings.reducedMotion = true
        const speedHint = control(window, "popupFanSpeedPercentDisabledHint")
        tryCompare(speedHint, "visible", true)
        compare(speedHint.text, "Disabled by reduced motion.")
        // Card info button carries an accessible name and reveals the approved tooltip on focus.
        const iconInfo = control(window, "dockPopupIconsCardInfoButton")
        compare(iconInfo.Accessible.name, "About icon sizes")
        ensureVisible(window, iconInfo)
        iconInfo.forceActiveFocus(Qt.TabFocusReason)
        let iconTooltip = null
        for (let i = 0; i < iconInfo.data.length; ++i) {
            if (iconInfo.data[i].objectName === "dockPopupIconsCardInfoTooltip")
                iconTooltip = iconInfo.data[i]
        }
        verify(iconTooltip !== null, "dockPopupIconsCardInfoTooltip")
        tryCompare(iconTooltip, "visible", true)
        compare(iconTooltip.text,
            "Changes icon size in each view. List and Detail share the same value. Appearance depends on your system icon theme.")
        window.close()
    }
    function collect(item: var, name: string, found: var): void {
        if (item.objectName === name) found.push(item)
        const children = item.data || item.children
        if (!children) return
        for (let index = 0; index < children.length; ++index)
            collect(children[index], name, found)
    }
    function test_generalPageGroupsRowsIntoCards(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "generalSettingsPage"))
        compare(view.currentPage, 1)
        const generalFrames = []
        collect(control(window, "settingsDockGeneral"), "settingsCardFrame", generalFrames)
        verify(generalFrames.length >= 3, "General owns Startup, System updates, and Animations cards")
        mouseClick(control(window, "dockSettingsPage"))
        compare(view.currentPage, 8)
        const frames = []
        collect(control(window, "settingsDockPage"), "settingsCardFrame", frames)
        const rows = []
        collect(control(window, "settingsDockPage"), "settingsRow", rows)
        const blockSeparators = []
        collect(control(window, "settingsDockPage"), "settingsSeparator", blockSeparators)
        verify(frames.length >= 3, "every dock group owns one card frame")
        verify(rows.length >= 4, "every dock preference row is a settings row")
        verify(blockSeparators.length >= 1)
        for (const frame of frames) {
            verify(frame.radius > 0)
            compare(frame.border.width, 1)
            // The fill must not vanish into the page background, which is what
            // happens when a card only paints the theme background color.
            verify(!Qt.colorEqual(frame.color, view.palette.window),
                "the card fill stays visible against the page background")
        }
        const row = rows[0]
        const separator = findChild(row, "settingsRowSeparator")
        verify(separator !== null)
        verify(separator.x >= row.leftPadding, "the separator is inset to the row text")
        fuzzyCompare(separator.y + separator.height, row.height, 1)
        // The last row of a group closes the card without a trailing line.
        verify(rows.some(candidate => !candidate.showSeparator))
        window.close()
    }
    function test_addItemEditorGroupsFieldsIntoOneCard(): void {
        const window = openWindow()
        const view = control(window, "dockSettingsView")
        mouseClick(control(window, "itemsSettingsPage"))
        mouseClick(control(window, "addDockItem"))
        const page = control(window, "addDockItemPage")
        tryCompare(page, "visible", true)
        grabImage(page)
        const card = findChild(page, "addItemFormCard")
        verify(card !== null)
        const frames = []
        collect(card, "settingsCardFrame", frames)
        compare(frames.length, 1, "the editor owns one grouped surface")
        const frame = frames[0]
        verify(frame.radius > 0)
        compare(frame.border.width, 1)
        verify(!Qt.colorEqual(frame.color, view.palette.window),
            "the card fill stays visible against the page background")
        verify(findChild(frame, "addItemType") !== null)
        verify(findChild(frame, "applicationSearch") !== null)
        // The result list overlays the form, so it cannot push the remaining
        // fields past the card.
        const height = page.implicitHeight
        page.browsing = true
        grabImage(page)
        fuzzyCompare(page.implicitHeight, height, 1)
        page.browsing = false
        window.close()
    }
    function test_emptyItemsShowsDetailsNote(): void {
        const window = createTemporaryObject(emptyItemsWindowFixture, test)
        window.open()
        verify(waitForRendering(window.contentItem))
        mouseClick(control(window, "itemsSettingsPage"))
        verify(control(window, "itemDetailsNote").visible)
        verify(!control(window, "itemDetailsTitle").visible)
        window.close()
    }
    function test_externalChangesSyncLiveWithoutClobberingPendingEdit(): void {
        const service = createTemporaryObject(serviceFixture, test)
        service.begin()
        service.draft.sizePercent = 130
        compare(service.settings.appearancePreviewActive, true)
        compare(service.settings.previewSizePercent, 130)
        // Mutate live-edited keys outside Settings while the editor is open.
        service.settings.topBarBrightnessOsdVisible = false
        service.settings.topBarShowBatteryPercentage = false
        service.settings.topBarWeatherUnit = "fahrenheit"
        compare(service.draft.topBarBrightnessOsdVisible, false)
        compare(service.draft.topBarShowBatteryPercentage, false)
        compare(service.draft.topBarWeatherUnit, "fahrenheit")
        // Pending edit stays intact.
        compare(service.draft.sizePercent, 130)
        compare(service.dirty, true)
        // Cancel clears only the pending draft and appearance preview.
        service.cancel()
        compare(service.settings.appearancePreviewActive, false)
        compare(service.draft.sizePercent, 100)
        compare(service.settings.topBarBrightnessOsdVisible, false)
        compare(service.settings.topBarShowBatteryPercentage, false)
        compare(service.settings.topBarWeatherUnit, "fahrenheit")
    }
    function test_openPanelSectionFocusesAndScrollsWithoutLosingEdits(): void {
        const window = createTemporaryObject(fixture, test)
        // Fresh window does not instantiate the settings view before first open.
        compare(window.view, null)
        const originalArtwork = window.settings.topBarClockMediaArtworkStyle
        const originalUnit = window.settings.topBarWeatherUnit

        // Cold load to Media focuses dashboardMediaArtworkStyle inside panel viewport.
        window.openPanelSection("media")
        tryCompare(window, "visible", true)
        verify(waitForRendering(window.contentItem))
        const view = control(window, "dockSettingsView")
        const tabs = control(window, "panelSettingsTabs")
        const viewport = control(window, "settingsPanelViewport")
        const artwork = control(window, "dashboardMediaArtworkStyle")
        const weather = control(window, "topBarWeatherUnit")
        tryCompare(view, "currentPage", 6)
        tryCompare(tabs, "currentIndex", 3)
        tryCompare(artwork, "activeFocus", true)
        tryVerify(function() {
            const top = artwork.mapToItem(view.scrollTarget(6).page, 0, 0).y
            return top >= viewport.contentY - 1
                && top + artwork.height <= viewport.contentY + viewport.height + 1
        })
        compare(window.settings.topBarClockMediaArtworkStyle, originalArtwork)
        compare(window.settings.topBarWeatherUnit, originalUnit)

        // Already visible with a pending unapplied edit: Dashboard shortcut preserves draft.
        view.settings.sizePercent = 125
        verify(window.hasPendingChanges)
        window.openPanelSection("dashboard")
        tryCompare(weather, "activeFocus", true)
        tryVerify(function() {
            const top = weather.mapToItem(view.scrollTarget(6).page, 0, 0).y
            return top >= viewport.contentY - 1
                && top + weather.height <= viewport.contentY + viewport.height + 1
        })
        verify(window.hasPendingChanges)
        compare(view.settings.sizePercent, 125)

        // Repeated opens: latest request wins.
        window.openPanelSection("dashboard")
        window.openPanelSection("media")
        window.openPanelSection("control-center")
        tryCompare(tabs, "currentIndex", 2)

        // Hidden within the 1 s unload grace window: reopening to Media targets artwork cleanly.
        window.close()
        tryCompare(window, "visible", false)
        verify(window.view !== null)
        window.openPanelSection("media")
        tryCompare(window, "visible", true)
        tryCompare(tabs, "currentIndex", 3)
        tryCompare(artwork, "activeFocus", true)

        // Normal open after a targeted open does not replay the previous panel section.
        window.close()
        tryCompare(window, "visible", false)
        window.open()
        tryCompare(window, "visible", true)
        tryCompare(control(window, "topBarClockTimeFormat"), "activeFocus", true)
        verify(!artwork.activeFocus)
        window.close()
    }
    component RadialControllerStub: QtObject {
        property bool available: true
        property bool packageInstalled: true
        property bool active: false
        property bool ownedByPunchi: false
        property bool previousStyleRecoverable: true
        property bool immutable: false
        property string effectiveStyle: "thumbnail_grid"
        property string effectiveStyleName: "Thumbnail Grid"
        property string effectiveStyleProvenance: "kde"
        property bool effectiveStyleVerified: true
        property string alternativeStyle: ""
        property bool alternativeUsesRadial: false
        property bool visualizationEnabled: true
        property var tabBoxBehavior: ({switchingMode: 0, desktopMode: 1, activitiesMode: 1, multiScreenMode: 0, minimizedMode: 0, applicationsMode: 0, highlightWindows: true, showTabBox: true, delayTime: 90})
        property string lastNoticeCode: ""
        property string lastError: ""
        property bool nextApplyResult: true
        property int setEnabledCalls: 0
        property bool lastRequestedEnabled: false
        property string lastExpectedStyle: ""
        property int writePrefsCalls: 0
        property var lastPrefs: null
        property int restoreDefaultCalls: 0
        property int refreshCalls: 0
        signal stateChanged()
        signal feedbackChanged()
        function setEnabled(enabled: bool, expectedStyle: string): bool {
            setEnabledCalls += 1
            lastRequestedEnabled = enabled
            lastExpectedStyle = expectedStyle
            if (!nextApplyResult) {
                lastNoticeCode = "conflict"
                feedbackChanged()
                return false
            }
            active = enabled
            ownedByPunchi = enabled
            effectiveStyle = enabled ? "punchi_radial" : "thumbnail_grid"
            effectiveStyleName = enabled ? "Punchi Radial" : "Thumbnail Grid"
            effectiveStyleProvenance = enabled ? "punchi" : "kde"
            stateChanged()
            return true
        }
        function restoreKdeDefault(): bool {
            restoreDefaultCalls += 1
            active = false
            ownedByPunchi = false
            effectiveStyle = "thumbnail_grid"
            effectiveStyleName = "Thumbnail Grid"
            effectiveStyleProvenance = "kde"
            lastNoticeCode = "fallback-default"
            stateChanged()
            feedbackChanged()
            return true
        }
        function writeVisualPreferences(prefs: var): bool {
            writePrefsCalls += 1
            lastPrefs = prefs
            return true
        }
        function clearFeedback(): void { lastNoticeCode = ""; lastError = ""; feedbackChanged() }
        function refresh(): void { refreshCalls += 1 }
    }
    component RadialShortcutsStub: QtObject {
        property bool active: false
        property bool providerAvailable: true
        property var windowSwitcherMainShortcuts: [
            {id: "forward", available: true, assigned: true, bindings: ["Alt+Tab", "Meta+Tab"]},
            {id: "reverse", available: true, assigned: false, bindings: []},
            {id: "currentAppForward", available: false, assigned: false, bindings: []},
            {id: "currentAppReverse", available: true, assigned: true, bindings: ["Alt+`"]}
        ]
        property var windowSwitcherAlternativeShortcuts: [
            {id: "altForward", available: true, assigned: false, bindings: []},
            {id: "altReverse", available: true, assigned: false, bindings: []},
            {id: "altCurrentAppForward", available: true, assigned: false, bindings: []},
            {id: "altCurrentAppReverse", available: true, assigned: false, bindings: []}
        ]
        property int refreshCalls: 0
        function refresh(): void { refreshCalls += 1 }
        onActiveChanged: if (active) refreshCalls += 1
    }
    component RadialKdeToolsStub: QtObject {
        property bool moduleAvailable: true
        property string lastOpenedModule: ""
        property int openCalls: 0
        function settingsModuleAvailable(module: string): bool { return moduleAvailable && module === "taskswitcher" }
        function openSettingsModule(module: string): bool {
            openCalls += 1
            lastOpenedModule = module
            return true
        }
    }
    Component {
        id: radialWindowFixture
        PunchiSettingsWindow {
            id: rw
            settings: PunchiShellSettings {}
            radialSwitcher: PunchiRadialSwitcherService {
                controller: RadialControllerStub {}
                settings: rw.settings
            }
            radialShortcutHints: RadialShortcutsStub {}
            kdeTools: RadialKdeToolsStub {}
        }
    }
    function test_radialSwitcherStagedApplyCancelConflictAndReset(): void {
        const window = createTemporaryObject(radialWindowFixture, test)
        const ctrl = window.radialSwitcher.controller
        window.open()
        tryCompare(window, "visible", true)
        const view = control(window, "dockSettingsView")
        view.currentPage = 7
        tryCompare(window.radialShortcutHints, "active", true)

        const toggle = control(window, "windowsRadialSwitcherToggle")
        const diagramLoader = control(window, "windowsRadialDiagramLoader")
        const sessionNotice = control(window, "windowsRadialSessionNotice")
        compare(toggle.checked, false)
        compare(diagramLoader.active, false)
        verify(sessionNotice.visible)
        compare(control(window, "windowsRadialThirdPartyNotice").visible, false)

        // Staging toggle marks dirty and loads static diagram preview without writing KWin.
        toggle.checked = true
        toggle.toggled()
        verify(window.hasPendingChanges)
        compare(ctrl.setEnabledCalls, 0)
        tryCompare(diagramLoader, "active", true)
        verify(diagramLoader.item !== null)
        verify(sessionNotice.visible)

        // Cancel reverts draft without touching KWin.
        window.close()
        tryCompare(window, "visible", false)
        compare(ctrl.setEnabledCalls, 0)
        compare(window.radialSwitcher.draftEnabled, false)

        // Reopen, stage toggle + visual preference, Apply writes both.
        window.open()
        tryCompare(window, "visible", true)
        const view2 = control(window, "dockSettingsView")
        view2.currentPage = 7
        verify(control(window, "windowsRadialSessionNotice").visible)
        const toggle2 = control(window, "windowsRadialSwitcherToggle")
        toggle2.checked = true
        toggle2.toggled()
        view2.settings.radialSwitcherCapacity = 10
        const orbitTile = control(window, "radialModeOrbit")
        tryVerify(function() { return orbitTile.width > 40 && orbitTile.height > 40 })
        // Pointer and keyboard selection are covered by RadialModeChooser. This
        // window's offscreen scroll viewport has no height, so the draft path
        // is activated through the tile's own clicked signal.
        orbitTile.clicked()
        compare(view2.settings.radialSwitcherRingMode, "rotating")
        const reserved = control(window, "radialModeReserved")
        compare(reserved.activeFocusOnTab, false)
        compare(view2.settings.radialSwitcherRingMode, "rotating")
        compare(orbitTile.selected, true)
        const description = control(window, "radialModeDescription")
        compare(description.text, "The ring rotates with the keyboard or the mouse wheel. The pointer holds the ring still.")
        control(window, "applyDockSettings").clicked()
        tryCompare(ctrl, "setEnabledCalls", 1)
        compare(ctrl.lastRequestedEnabled, true)
        compare(ctrl.lastExpectedStyle, "thumbnail_grid")
        compare(window.radialSwitcher.active, true)
        compare(window.settings.radialSwitcherCapacity, 10)
        compare(window.settings.radialSwitcherRingMode, "rotating")
        verify(ctrl.writePrefsCalls >= 1)
        compare(ctrl.lastPrefs.ringMode, "rotating")

        // Reset defaults resets visual draft fields without changing active KWin switcher.
        const beforeDisableCalls = ctrl.setEnabledCalls
        control(window, "resetDockSettings").clicked()
        compare(view2.settings.radialSwitcherCapacity, 8)
        compare(view2.settings.radialSwitcherRingMode, "fixed")
        compare(ctrl.setEnabledCalls, beforeDisableCalls)
        compare(window.radialSwitcher.active, true)

        // Conflict on Accept keeps window open and shows approved conflict notice.
        ctrl.nextApplyResult = false
        toggle2.checked = false
        toggle2.toggled()
        control(window, "acceptDockSettings").clicked()
        tryCompare(ctrl, "lastNoticeCode", "conflict")
        compare(window.visible, true)
        compare(control(window, "windowsRadialConflictNotice").visible, true)
        verify(control(window, "windowsRadialSessionNotice").visible)
        window.close()
    }
    function test_radialProvenanceExternalUnownedPackageWarningAndShortcuts(): void {
        const window = createTemporaryObject(radialWindowFixture, test)
        const ctrl = window.radialSwitcher.controller
        window.open()
        tryCompare(window, "visible", true)
        control(window, "dockSettingsView").currentPage = 7
        tryCompare(window.radialShortcutHints, "active", true)

        // Third-party notice appears ONLY for verified "third-party".
        const tpNotice = control(window, "windowsRadialThirdPartyNotice")
        compare(tpNotice.visible, false)
        ctrl.effectiveStyleProvenance = "unknown"
        ctrl.stateChanged()
        compare(tpNotice.visible, false)
        ctrl.effectiveStyleProvenance = "third-party"
        ctrl.stateChanged()
        compare(tpNotice.visible, true)

        // External unowned Radial disables toggle, shows notice #4 & Restore KDE default button.
        ctrl.active = true
        ctrl.ownedByPunchi = false
        ctrl.effectiveStyleProvenance = "punchi"
        ctrl.stateChanged()
        compare(control(window, "windowsRadialSwitcherToggle").enabled, false)
        compare(control(window, "restoreKdeDefaultSwitcher").visible, true)
        verify(control(window, "windowsRadialSwitchNote").text.indexOf("enabled in KDE") >= 0)
        control(window, "restoreKdeDefaultSwitcher").clicked()
        compare(ctrl.restoreDefaultCalls, 1)
        compare(control(window, "windowsRadialFallbackNotice").visible, true)

        // Package unavailable: verified clause only appears when effectiveStyleVerified === true.
        ctrl.packageInstalled = false
        ctrl.effectiveStyleVerified = false
        ctrl.stateChanged()
        const pkgWarn = control(window, "windowsRadialPackageWarning")
        compare(pkgWarn.visible, true)
        verify(pkgWarn.text.indexOf("unchanged") < 0)
        ctrl.effectiveStyleVerified = true
        ctrl.stateChanged()
        verify(pkgWarn.text.indexOf("unchanged") >= 0)

        // Visualization disabled warning.
        ctrl.visualizationEnabled = false
        ctrl.stateChanged()
        compare(control(window, "windowsRadialVisWarning").visible, true)

        // Configure in KDE launches kcm_kwintabbox via adapter.
        control(window, "openKdeTaskSwitcher").clicked()
        compare(window.kdeTools.lastOpenedModule, "taskswitcher")

        // Shortcut disclosures start collapsed; expand explicitly before checking
        // the nested alternative section and independent behavior section.
        const refreshBefore = window.radialShortcutHints.refreshCalls
        const shortcutsToggle = control(window, "windowsRadialShortcutsToggle")
        const shortcutsContent = control(window, "windowsRadialShortcutsContent")
        compare(shortcutsContent.visible, false)
        shortcutsToggle.checked = true
        shortcutsToggle.toggled()
        tryVerify(function() { return shortcutsContent.visible })
        const advToggle = control(window, "windowsRadialAdvancedToggle")
        const advSection = control(window, "windowsRadialAdvancedSection")
        compare(advSection.visible, false)
        advToggle.checked = true
        advToggle.toggled()
        tryVerify(function() { return advSection.visible })
        const behaviorToggle = control(window, "windowsRadialBehaviorToggle")
        const behaviorSection = control(window, "windowsRadialBehaviorSection")
        compare(behaviorSection.visible, false)
        behaviorToggle.checked = true
        behaviorToggle.toggled()
        tryVerify(function() { return behaviorSection.visible })
        compare(window.radialShortcutHints.refreshCalls, refreshBefore)
        compare(window.hasPendingChanges, false)
        window.close()
    }
    function test_radialShortcutHintsRefreshAndKdeLauncher(): void {
        const window = createTemporaryObject(radialWindowFixture, test)
        window.kdeTools.moduleAvailable = false
        window.open()
        tryCompare(window, "visible", true)
        const view = control(window, "dockSettingsView")
        view.currentPage = 7
        const hints = window.radialShortcutHints
        tryCompare(hints, "active", true)
        compare(hints.refreshCalls, 1)
        const notice = control(window, "windowsRadialSessionNotice")
        verify(notice.visible)
        compare(control(window, "windowsRadialSessionNoticeText").text,
            "If the changes don’t appear when you reopen the window switcher, save your work. You may need to sign out and sign back in.")
        verify(findChild(window.contentItem, "windowsRadialSessionHint") === null)
        verify(findChild(window.contentItem, "windowsRadialSessionHintTooltip") === null)
        const button = control(window, "openKdeTaskSwitcher")
        verify(button.visible)
        compare(button.enabled, false)
        const shortcutsToggle = control(window, "windowsRadialShortcutsToggle")
        compare(shortcutsToggle.checked, false)
        shortcutsToggle.checked = true
        shortcutsToggle.toggled()
        tryVerify(function() { return control(window, "windowsRadialShortcutsContent").visible })
        const forward = control(window, "radialMainShortcut-forward")
        verify(forward !== null)
        compare(control(window, "radialMainShortcut-forward-binding-0").text, "Alt+Tab")
        compare(control(window, "radialMainShortcut-forward-binding-1").text, "Meta+Tab")
        compare(control(window, "radialMainShortcut-currentAppForward-status").text, "Unavailable")

        window.kdeTools.moduleAvailable = true
        tryCompare(button, "enabled", true)
        view.settings.radialSwitcherCapacity = 10
        verify(window.hasPendingChanges)
        button.clicked()
        compare(window.kdeTools.openCalls, 1)
        compare(window.kdeTools.lastOpenedModule, "taskswitcher")
        compare(window.hasPendingChanges, true)
        compare(view.settings.radialSwitcherCapacity, 10)
        compare(shortcutsToggle.checked, true)
        verify(notice.visible)

        view.currentPage = 1
        tryCompare(hints, "active", false)
        compare(hints.refreshCalls, 1)
        view.currentPage = 7
        tryCompare(hints, "active", true)
        compare(hints.refreshCalls, 2)
        control(window, "settingsDockWindows").syncProviders()
        compare(hints.refreshCalls, 3)
        window.close()
    }
}
