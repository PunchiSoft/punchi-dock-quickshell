// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Punchi.Kde as Native
import "../../components"
import "../../config"
import "../../config/PunchiPanelLayers.js" as PunchiPanelLayers
import "../../adapters/kde"
import "../../services"

// Quickshell host of the top panel for one screen. The surface is anchored to
// the top edge, reserves the bar height while the panel is enabled, and keeps
// the transparent allocation input-transparent outside the bar and the open
// popup. The view is a plain Qt Quick item; this file owns the window concerns.
PanelWindow {
    id: root
    readonly property ShellScreen panelScreen: root.screen
    required property PunchiShellSettings settings
    required property var services
    property var menuController: null
    property var screenPolicy: null
    property var memoryControl: null
    property bool primaryBar: true
    property bool configuring: false
    // Usable rect for popup geometry, supplied by the composition from the
    // Punchi dock's exclusive zones. A bar mounted without a dock keeps the
    // whole screen, so the existing probes and direct tests still work.
    property rect workArea: root.panelScreen
        ? Qt.rect(0, 0, root.panelScreen.width, root.panelScreen.height)
        : Qt.rect(0, 0, 0, 0)
    signal settingsRequested()
    signal panelSettingsRequested(string section)
    readonly property string screenKey: root.panelScreen ? root.panelScreen.name : ""
    readonly property bool windowAllowed: root.settings.topBarEnabled
    readonly property bool menuMapped: root.menuController !== null
        && root.screenKey.length > 0 && root.menuController.isMapped(root.screenKey)
    readonly property bool topBarOverMenu: root.settings.topBarOverMenu
    // Punchi Menu owns the whole screen while it is mapped, including its
    // closing fade. Unless this bar explicitly opted in, hide its visual and
    // input surface but keep any exclusive reservation so windows do not resize.
    readonly property bool menuObscuresBar: root.menuMapped && !root.topBarOverMenu
    readonly property string visibilityMode: root.settings ? root.settings.topBarVisibility : "reserve"
    readonly property bool contact: !!(root.services && root.services.windowVisibility
        && root.services.windowVisibility.available
        && root.services.windowVisibility.overlaps(Qt.rect(
            root.screenGeometry.x, root.screenGeometry.y, root.screenGeometry.width, view.barHeight)))
    readonly property bool touchingWindow: !!(root.services && root.services.windowVisibility
        && root.services.windowVisibility.available
        && root.services.windowVisibility.overlaps(Qt.rect(
            root.screenGeometry.x, root.screenGeometry.y, root.screenGeometry.width, view.barHeight + 2)))
    readonly property bool barContact: root.visibilityMode === "reserve"
        ? root.touchingWindow : root.contact
    readonly property bool dodgeHidden: root.visibilityMode === "dodge-windows" && root.contact
        && !view.criticalHold
    readonly property bool barAllowed: root.windowAllowed && !root.fullscreenCovered
        && !root.dodgeHidden && !root.menuObscuresBar
    readonly property bool barShown: root.barAllowed && visibilityController.surfaceVisible
    readonly property int edgeHeight: Math.max(2, root.settings.metrics.padding)
    readonly property real barInputHeight: root.barShown
        ? Math.ceil(view.barHeight * visibilityController.boundedSlideProgress) : 0
    readonly property var screenGeometry: root.panelScreen
        ? Qt.rect(root.panelScreen.x, root.panelScreen.y, root.panelScreen.width, root.panelScreen.height) : Qt.rect(0, 0, 1, 1)
    readonly property bool fullscreenCovered: !!(root.windowAllowed
        && root.services && root.services.windowVisibility
        && root.services.windowVisibility.available
        && root.services.windowVisibility.overlapsFullscreen(Qt.rect(
            root.screenGeometry.x, root.screenGeometry.y, root.screenGeometry.width, view.barHeight)))
    // Observable host state for the session probe and the shell composition.
    readonly property int reservedHeight: view.barHeight
    readonly property bool popupOpen: view.popupOpen
    readonly property bool popupBusy: view.popupOpen || view.activePopup !== null
    readonly property alias appLauncher: applicationLauncher
    visible: root.windowAllowed && !root.fullscreenCovered && !root.dodgeHidden
    anchors.top: root.windowAllowed
    anchors.left: root.windowAllowed
    anchors.right: root.windowAllowed
    exclusiveZone: root.windowAllowed && !root.fullscreenCovered
        && root.visibilityMode === "reserve" ? view.barHeight : 0
    exclusionMode: root.windowAllowed && !root.fullscreenCovered
        && root.visibilityMode === "reserve"
        ? ExclusionMode.Normal : ExclusionMode.Ignore
    implicitWidth: root.panelScreen ? root.panelScreen.width : 1
    implicitHeight: root.windowAllowed && root.panelScreen ? root.panelScreen.height : 1
    color: "transparent"
    // An opted-in bar rises above the menu only while the menu is mapped.
    // qmllint disable unqualified
    WlrLayershell.layer: PunchiPanelLayers.topBarUsesOverlay(
        root.menuMapped, root.topBarOverMenu) ? WlrLayer.Overlay : WlrLayer.Top
    // qmllint enable unqualified
    // KWin uses the "dock" namespace for panels that remain visible during
    // Peek at Desktop. Normal windows are moved aside by the compositor.
    WlrLayershell.namespace: "dock"
    WlrLayershell.keyboardFocus: root.barShown && view.popupOpen
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // The full-screen allocation is transparent; only the bar and the open
    // popup accept input, and the popup is clamped inside the same screen.
    mask: Region {
        Region {
            x: 0
            y: 0
            width: root.width
            height: Math.max(root.barInputHeight,
                visibilityController.autoHide && root.barAllowed && !nativeEdge.available ? root.edgeHeight : 0)
        }
        Region {
            x: root.barShown ? view.popupRegion.x : 0
            y: root.barShown ? Math.round(view.popupRegion.y + barSlide.y) : 0
            width: root.barShown ? view.popupRegion.width : 0
            height: root.barShown ? view.popupRegion.height : 0
        }
        Region {
            x: root.barShown ? view.submenuRegion.x : 0
            y: root.barShown ? Math.round(view.submenuRegion.y + barSlide.y) : 0
            width: root.barShown ? view.submenuRegion.width : 0
            height: root.barShown ? view.submenuRegion.height : 0
        }
    }
    onWindowAllowedChanged: if (!root.windowAllowed) view.closePopups()
    onFullscreenCoveredChanged: if (root.fullscreenCovered) view.closePopups()
    onBarShownChanged: if (!root.barShown) view.closePopups()
    PunchiPanelVisibilityController {
        id: visibilityController
        autoHide: root.visibilityMode === "autohide" && !(root.settings.avoidInnerEdgeAutoHide
            && root.screenPolicy && root.screenPolicy.isSharedEdge(root.panelScreen, "top"))
        configuring: root.configuring
        pointerInside: (autoHide && view.barHovered) || barHover.hovered || nativeEdge.pointerInside
        menuOpen: view.popupOpen || (root.menuMapped && root.topBarOverMenu)
        keyboardFocused: root.barShown && view.Window.active
        criticalHold: view.criticalHold
        reducedMotion: root.settings.effectiveReducedMotion
        transitionDuration: root.settings.slideDuration
    }
    Native.AutoHideEdge {
        id: nativeEdge
        edge: "top"
        enabled: root.barAllowed && visibilityController.autoHide && root.width > 0
        armed: enabled && !visibilityController.surfaceVisible
        retainPointer: true
        width: root.width
        height: root.edgeHeight
        screenName: root.screenKey
        onRevealRequested: visibilityController.reveal()
    }
    Item {
        // Qt Quick visits this edge surface during hover hit testing even when
        // disabled. Keep it behind the panel so its buttons receive hover.
        z: -1
        width: root.width
        height: Math.max(root.barInputHeight, !nativeEdge.available ? root.edgeHeight : 0)
        enabled: root.barAllowed && visibilityController.autoHide
        HoverHandler {
            id: barHover
            blocking: false
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }
    }
    PunchiTopBarStatePublisher {
        id: statePublisher
        menuController: root.menuController
        screenKey: root.screenKey
        visible: root.barShown
        effectiveHeight: view.barHeight
    }
    PunchiDesktopApplicationAdapter {
        id: applicationLauncher
        activationItem: view
    }
    PunchiApplicationContextService {
        id: quickAppContext
        entries: root.services ? root.services.applicationCatalog : null
        adapter: applicationLauncher
        settings: root.settings
        onRequestRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: quick app context request rejected:", appId)
        }
    }
    LazyLoader {
        id: audioMixerLoader
        active: view.visible && view.audioDetailActive
        component: Component {
            PunchiAudioMixerService {
                provider: PunchiAudioMixerAdapter { active: true }
                preferences: root.services ? root.services.audioPreferences : null
            }
        }
    }
    Binding {
        target: root.services
        property: "clockBalloonOpen"
        value: view.clockBalloonOpen
        when: root.services !== null
    }
    Binding {
        target: root.services
        property: "clockBalloonTab"
        value: view.clockBalloonTab
        when: root.services !== null
    }
    PunchiTopBarView {
        id: view
        audioMixer: audioMixerLoader.item
        objectName: "topBarView"
        visible: root.barShown
        enabled: root.barShown
        width: root.width
        height: root.height
        transform: Translate {
            id: barSlide
            y: -view.barHeight * (1 - visibilityController.boundedSlideProgress)
        }
        now: root.services ? root.services.clock.date : new Date()
        controls: root.services
        recentFiles: root.services ? root.services.recentFiles : null
        sessionActions: root.services ? root.services.sessionActions : null
        updateNotice: root.services ? root.services.updateNotice : null
        userDisplayName: root.services && root.services.userProfile ? root.services.userProfile.displayName : ""
        shortcutHints: root.services && root.services.shortcutHints ? root.services.shortcutHints : null
        visibilityMode: root.visibilityMode
        floatingMode: root.settings ? root.settings.topBarFloating : "panel"
        opacityMode: root.settings ? root.settings.topBarOpacity : "opaque"
        contact: root.barContact
        floatingAttachOnContact: root.settings ? root.settings.topBarFloatingAttachOnContact : true
        configuredBarHeight: root.settings ? root.settings.topBarHeight : 48
        configuredIconSize: root.settings ? root.settings.topBarIconSize : 22
        clockTimeFormat: root.settings ? root.settings.topBarClockTimeFormat : "system"
        clockDateFormat: root.settings ? root.settings.topBarClockDateFormat : "system"
        clockAlignment: root.settings ? root.settings.topBarClockAlignment : "center"
        clockPopupMode: root.settings ? root.settings.topBarClockPopupMode : "balloon"
        performanceAlerts: root.settings?.topBarPerformanceAlerts ?? ({})
        clockShowCpuPill: root.settings ? root.settings.topBarClockShowCpuPill : true
        clockShowMediaPill: root.settings ? root.settings.topBarClockShowMediaPill : true
        clockShowWeatherPill: root.settings ? root.settings.topBarClockShowWeatherPill : false
        clockMediaSpectrumMulticolor: root.settings ? root.settings.topBarClockMediaSpectrumMulticolor : true
        clockMediaArtworkStyle: root.settings ? root.settings.topBarClockMediaArtworkStyle : "rounded"
        clockMediaLayout: root.settings ? root.settings.topBarClockMediaLayout : "classic"
        showBatteryPercentage: root.settings.topBarShowBatteryPercentage
        onShowBatteryPercentageRequested: value => root.settings.topBarShowBatteryPercentage = value
        powerProfileColorEnabled: root.settings ? root.settings.topBarPowerProfileColorEnabled : true
        powerSaverColor: root.settings ? root.settings.topBarPowerSaverColor : "blue"
        balancedColor: root.settings ? root.settings.topBarBalancedColor : "normal"
        performanceColor: root.settings ? root.settings.topBarPerformanceColor : "red"
        trayEnabled: root.settings ? root.settings.topBarThirdPartyTrayEnabled : true
        panelCanAutoHide: root.visibilityMode === "autohide" || root.visibilityMode === "dodge-windows"
        trayAutoHideEnabled: root.settings ? root.settings.topBarTrayAutoHideEnabled : false
        trayRevealAnimation: root.settings ? root.settings.topBarTrayRevealAnimation : "elastic"
        trayItemModes: root.settings ? root.settings.topBarTrayItemModes : ({})
        onTrayItemModeRequested: function(appKey, mode) {
            if (root.settings) root.settings.setTopBarTrayItemMode(appKey, mode)
        }
        hostInfo: root.services ? root.services.distributionInfo : null
        menuButtonIcon: root.settings ? root.settings.topBarMenuButtonIcon : "start-here-kde"
        menuButtonShowText: root.settings ? root.settings.topBarMenuButtonShowText : true
        menuButtonText: root.settings ? root.settings.topBarMenuButtonText : ""
        controlCenterKeepOpen: root.settings ? root.settings.controlCenterKeepOpen : false
        notificationFallbackEnabled: root.settings
            ? root.settings.notificationFallbackEnabled : false
        notificationFallbackHistoryEnabled: root.settings
            ? root.settings.notificationFallbackHistoryEnabled : false
        onControlCenterKeepOpenRequested: function(value) {
            if (root.settings) root.settings.controlCenterKeepOpen = value
        }
        controlCenterLayout: root.settings ? root.settings.controlCenterLayout : "compact"
        panelItemModes: root.settings ? root.settings.panelItemModes : ({})
        panelShowAll: root.settings ? root.settings.panelShowAll : false
        controlCenterItemModes: ({})
        controlCenterShowAll: false
        controlCenterMode: root.settings ? root.settings.controlCenterMode : "auto"
        controlCenterCustom: root.settings ? root.settings.controlCenterCustom : false
        controlCenterScale: root.settings ? root.settings.controlCenterScale : 100
        workArea: root.workArea
        screenGeometry: root.screenGeometry
        primaryBar: root.primaryBar
        reducedMotion: root.settings.effectiveReducedMotion
        screenName: root.screenKey
        screenIndex: {
            if (!root.panelScreen) return 0
            for (let i = 0; i < Quickshell.screens.length; ++i) {
                if (Quickshell.screens[i] === root.panelScreen
                        || Quickshell.screens[i].name === root.screenKey)
                    return i
            }
            return 0
        }
        onDockSettingsRequested: root.settingsRequested()
        onPanelSettingsRequested: function(section) { root.panelSettingsRequested(section) }
        onEnableNotificationFallbackRequested: {
            if (root.settings) {
                root.settings.notificationFallbackEnabled = true
                root.settings.notificationFallbackHistoryEnabled = true
            }
        }
        onMemoryReleaseRequested: if (root.memoryControl) root.memoryControl.scheduleTrim(2500)
        onClipboardRequested: if (root.services) root.services.clipboard.open()
        onKrunnerRequested: if (root.services) root.services.launchKRunner()
        onBluetoothPairingRequested: if (root.services) root.services.launchBluetoothWizard()
        onKdeConnectRequested: if (root.services) root.services.launchKdeConnect()
        screenCaptureAvailable: !!(root.services && root.services.screenCaptureAvailable)
        onScreenCaptureRequested: recording => {
            if (root.services && !root.services.launchScreenCapture(recording)) {
                console.warn("Punchi: could not start Spectacle for screen capture")
                view.openQuickControls()
            }
        }
        displayOsdAvailable: !!(root.services && root.services.displayOsdAvailable)
        desktopCubeAvailable: !!(root.services && root.services.desktopCubeAvailable)
        multipleScreens: Quickshell.screens.length >= 2
        onDisplayOsdRequested: if (root.services) root.services.launchDisplayOsd()
        onDesktopOverviewRequested: if (root.services) root.services.launchDesktopOverview()
        onDesktopCubeRequested: if (root.services) root.services.launchDesktopCube()
        onDesktopWindowActivateRequested: function(winId, desktopId) {
            if (root.services) root.services.activateDesktopWindow(winId, desktopId)
        }
        controlCenterPinnedApps: root.settings ? root.settings.controlCenterPinnedApps : []
        quickAppContextService: quickAppContext
        onControlCenterQuickAppLaunchRequested: desktopId => {
            if (!applicationLauncher.launch(desktopId))
                console.warn("Punchi Dock Quickshell: quick app launch rejected", desktopId)
        }
        onControlCenterQuickAppActionRequested: function(desktopId, actionId) {
            if (!applicationLauncher.launchAction(desktopId, actionId))
                console.warn("Punchi Dock Quickshell: quick app action rejected", desktopId, actionId)
        }
        onControlCenterQuickAppPinRequested: desktopId => {
            if (root.settings) root.settings.addControlCenterApp(desktopId)
        }
        onControlCenterQuickAppRemoveRequested: desktopId => {
            if (root.settings) root.settings.removeControlCenterApp(desktopId)
        }
        onSettingsModuleRequested: function(module) {
            if (root.services) root.services.openSettingsModule(module)
        }
        onPlasmaWeatherRequested: if (root.services) root.services.launchPlasmaWeather()
        onKweatherRequested: if (root.services) root.services.launchKWeather()
        onWeatherUnitRequested: function(unit) {
            if (root.settings) root.settings.topBarWeatherUnit = unit
        }
        onAboutRequested: if (root.services) root.services.openAbout()
        onSystemSettingsRequested: if (root.services) root.services.openSystemSettings()
        onDiscoverRequested: {
            if (!applicationLauncher.launch("org.kde.discover.desktop"))
                console.warn("Punchi Dock Quickshell: Discover launch rejected")
        }
        Connections {
            target: root.services && root.services.media ? root.services.media : null
            ignoreUnknownSignals: true
            function onOpenPlayerFallbackRequested(desktopEntry, playerName) {
                const candidate = String(desktopEntry || "").trim()
                if (candidate.length > 0) {
                    const desktopId = candidate.endsWith(".desktop") ? candidate : candidate + ".desktop"
                    if (applicationLauncher.launch(desktopId)) {
                        view.closePopups()
                        return
                    }
                }
                const lower = String(playerName || "").trim().toLowerCase().replace(/\s+/g, "-")
                if (lower.length > 0 && applicationLauncher.launch(lower + ".desktop"))
                    view.closePopups()
            }
            function onActivatePlayerWindowRequested(desktopEntry, playerName) {
                if (!root.services) return
                if (typeof root.services.activatePlayerWindow === "function") {
                    root.services.activatePlayerWindow(desktopEntry, playerName)
                    return
                }
                const candidate = String(desktopEntry || "").trim()
                if (candidate.length > 0 && root.services.activateDesktopWindow("", candidate)) {
                    view.closePopups()
                    return
                }
                const lower = String(playerName || "").trim().toLowerCase().replace(/\s+/g, "-")
                if (lower.length > 0 && root.services.activateDesktopWindow("", lower))
                    view.closePopups()
            }
        }
        Connections {
            target: root.services
            ignoreUnknownSignals: true
            function onPlayerWindowActivated() {
                view.closePopups()
            }
        }
        onSystemMonitorRequested: if (root.services) root.services.openSystemMonitor()
        onRecentFileRequested: function(resource) {
            const history = root.services ? root.services.recentFiles : null
            if (history && !applicationLauncher.openRecent(history.documents, resource))
                console.warn("Punchi Dock Quickshell: recent file launch rejected")
        }
        onSessionActionRequested: function(action) {
            if (root.services) root.services.requestSessionAction(action)
        }
    }
}
