// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Punchi.Kde as Native
import "../../config"
import "../../config/PunchiControlCenterGeometry.js" as PunchiControlCenterGeometry
import "../../config/PunchiPanelItems.js" as PunchiPanelItems
import "../../services"

// Composition of the optional top panel and its panel-owned screen/desktop
// filters. Keeping it out of shell.qml leaves the shell as a pure mount point.
Item {
    id: root
    required property PunchiShellSettings settings
    property var services: null
    property var sharedDistribution: null
    property var sharedApplicationCatalog: null
    property var updateNotice: null
    property var sharedSessionActions: null
    property var memoryControl: null
    required property var menuController
    required property var screens
    required property var runningApplications
    required property string primaryScreenName
    // Punchi dock instances on the composed screens. The top panel's own bar is
    // the anchor and is not subtracted again; only the dock's exclusive zone
    // reduces the work area. Foreign Plasma panel reserves are not exposed by
    // Qt Wayland and stay outside this geometry source.
    property var dockWindows: []
    property bool configuring: false
    signal settingsRequested()
    signal panelSettingsRequested(string section)
    readonly property var runtimeItem: topBarRuntimeLoader.item
    readonly property var instances: root.runtimeItem
        ? root.runtimeItem.instances : []
    readonly property bool desktopAllowed: root.runtimeItem
        ? root.runtimeItem.desktopAllowed : true
    readonly property var trayService: root.runtimeItem && root.runtimeItem.activeServices
        ? root.runtimeItem.activeServices.tray : null
    // Radio providers follow the panel. The restore intent survives its unload.
    PunchiAirplaneModeService {
        id: airplaneModeService
        network: root.runtimeItem?.ownedServices?.network ?? null
        bluetooth: root.runtimeItem?.ownedServices?.bluetooth ?? null
    }
    function workAreaFor(screen): var {
        if (!screen) return Qt.rect(0, 0, 0, 0)
        let left = 0, right = 0, bottom = 0
        for (const dock of root.dockWindows || []) {
            if (!dock || !dock.screen || dock.screen.name !== screen.name) continue
            const zone = Math.max(0, dock.exclusiveZone || 0)
            if (zone === 0) continue
            const edge = dock.preferences ? dock.preferences.dockEdge : "bottom"
            if (edge === "left") left = Math.max(left, zone)
            else if (edge === "right") right = Math.max(right, zone)
            else bottom = Math.max(bottom, zone)
        }
        // The top-panel own reserve is its anchor and is not subtracted here.
        const area = PunchiControlCenterGeometry.workArea(screen.width, screen.height,
            left, right, bottom, 0)
        return Qt.rect(area.x, area.y, area.width, area.height)
    }
    // Height the bar takes from other surfaces on this screen.
    function reserveFor(screen): real {
        const bar = screen ? root.instances.find(entry => entry && entry.screen
            && entry.screen.name === screen.name) : null
        return bar ? Math.max(0, bar.exclusiveZone) : 0
    }
    visible: false
    width: 0
    height: 0
    Native.RuntimeMemoryControl { id: ownedMemoryControl }
    readonly property var effectiveMemoryControl: root.memoryControl !== null
        ? root.memoryControl : ownedMemoryControl
    Binding {
        target: root.effectiveMemoryControl
        property: "busy"
        value: !!(root.menuController && (root.menuController.openScreenKey || root.menuController.mappedScreenKey))
            || root.instances.some(bar => bar && bar.popupBusy)
    }
    LazyLoader {
        id: topBarRuntimeLoader
        active: root.settings.topBarEnabled
        onActiveChanged: if (!active) root.effectiveMemoryControl.scheduleTrim(1500)
        component: Component {
            QtObject {
                id: runtime
                readonly property alias instances: bars.instances
                readonly property bool desktopAllowed: desktopPolicy.allowed
                readonly property var ownedServices: root.services === null ? ownedServicesLoader.item : null
                readonly property LazyLoader ownedServicesLoader: LazyLoader {
                    active: root.services === null
                    component: Component {
                        PunchiTopBarServices {
                            settings: root.settings
                            sharedDistribution: root.sharedDistribution
                            sharedApplicationCatalog: root.sharedApplicationCatalog
                            runningApplications: root.runningApplications
                            updateNotice: root.updateNotice
                            sharedSessionActions: root.sharedSessionActions
                            sharedAirplaneMode: airplaneModeService
                        }
                    }
                }
                readonly property var activeServices: root.services !== null
                    ? root.services : runtime.ownedServices
                readonly property var primaryAppLauncher: {
                    const list = runtime.bars.instances || []
                    const primary = list.find(entry => entry && entry.primaryBar) || list[0]
                    return primary ? primary.appLauncher : null
                }
                readonly property Binding notificationLauncherBinding: Binding {
                    target: runtime.activeServices ? runtime.activeServices : null
                    property: "notificationLauncher"
                    value: runtime.primaryAppLauncher
                    when: runtime.activeServices !== null && runtime.primaryAppLauncher !== null
                }
                readonly property PunchiPanelScreenPolicy panelScreenPolicy: PunchiPanelScreenPolicy {
                    settings: root.settings
                    dockSettings: root.settings
                    connectedScreens: root.screens
                    primaryScreenName: root.primaryScreenName
                }
                readonly property PunchiPanelDesktopPolicy desktopPolicy: PunchiPanelDesktopPolicy {
                    settings: root.settings
                    runningApplications: root.runningApplications
                }
                readonly property bool keyLockOsdEnabled: PunchiPanelItems.mode(
                    root.settings.panelItemModes, "keylocks") !== "hidden"
                property bool keyLockOsdVisible: false
                property string keyLockOsdKind: "caps"
                property bool keyLockOsdState: false
                property int keyLockOsdRevision: 0
                property bool notificationOsdVisible: false
                property string notificationOsdAppName: ""
                property string notificationOsdAppIcon: ""
                property bool notificationOsdAppIconIsFile: false
                property int notificationOsdRevision: 0
                readonly property var osdScreen: {
                    const list = runtime.panelScreenPolicy.activeScreens
                    if (root.primaryScreenName.length > 0) {
                        const match = list.find(entry => entry && entry.name === root.primaryScreenName)
                        if (match) return match
                    }
                    return list.length > 0 ? list[0] : null
                }
                readonly property Connections keyLockEvents: Connections {
                    target: runtime.activeServices && runtime.activeServices.keyLocks
                        ? runtime.activeServices.keyLocks : null
                    ignoreUnknownSignals: true
                    function onLockToggled(kind, enabled) {
                        if (!runtime.keyLockOsdEnabled || !runtime.osdScreen) return
                        runtime.keyLockOsdKind = kind
                        runtime.keyLockOsdState = enabled
                        runtime.keyLockOsdRevision += 1
                        runtime.keyLockOsdVisible = true
                    }
                }
                readonly property LazyLoader keyLockOsdLoader: LazyLoader {
                    active: runtime.keyLockOsdVisible && runtime.keyLockOsdEnabled && runtime.osdScreen !== null
                    component: Component {
                        PunchiTopBarKeyLockOsd {
                            screen: runtime.osdScreen
                            lockKind: runtime.keyLockOsdKind
                            lockEnabled: runtime.keyLockOsdState
                            triggerRevision: runtime.keyLockOsdRevision
                            reducedMotion: root.settings.reducedMotion
                            onFinished: runtime.keyLockOsdVisible = false
                        }
                    }
                }
                readonly property Connections notificationOsdEvents: Connections {
                    target: runtime.activeServices ? runtime.activeServices : null
                    ignoreUnknownSignals: true
                    function onNotificationAppUnavailable(appName, appIcon, appIconIsFile) {
                        const locked = runtime.activeServices && runtime.activeServices.notificationFallback
                            ? runtime.activeServices.notificationFallback.screenLocked : false
                        if (locked || !runtime.osdScreen) return
                        runtime.notificationOsdAppName = appName
                        runtime.notificationOsdAppIcon = appIcon
                        runtime.notificationOsdAppIconIsFile = appIconIsFile
                        runtime.notificationOsdRevision += 1
                        runtime.notificationOsdVisible = true
                    }
                }
                readonly property LazyLoader notificationOsdLoader: LazyLoader {
                    active: runtime.notificationOsdVisible && runtime.osdScreen !== null
                    component: Component {
                        PunchiTopBarNotificationOsd {
                            screen: runtime.osdScreen
                            appName: runtime.notificationOsdAppName
                            appIcon: runtime.notificationOsdAppIcon
                            appIconIsFile: runtime.notificationOsdAppIconIsFile
                            triggerRevision: runtime.notificationOsdRevision
                            reducedMotion: root.settings.reducedMotion
                            onFinished: runtime.notificationOsdVisible = false
                        }
                    }
                }
                readonly property var audioWarnings: runtime.activeServices
                    ? runtime.activeServices.audioWarnings : null
                readonly property LazyLoader audioWarningOsdLoader: LazyLoader {
                    active: !!(runtime.audioWarnings && runtime.audioWarnings.warningVisible
                        && runtime.osdScreen !== null
                        && !runtime.audioWarnings.screenLocked)
                    component: Component {
                        PunchiTopBarAudioWarningOsd {
                            screen: runtime.osdScreen
                            warningKind: runtime.audioWarnings ? runtime.audioWarnings.warningKind : ""
                            volumePercent: runtime.audioWarnings ? runtime.audioWarnings.warningPercent : 100
                            triggerRevision: runtime.audioWarnings ? runtime.audioWarnings.warningRevision : 0
                            reducedMotion: root.settings.reducedMotion
                            onFinished: if (runtime.audioWarnings) runtime.audioWarnings.dismiss()
                        }
                    }
                }
                readonly property var fallbackPopups: runtime.activeServices
                    && runtime.activeServices.notificationFallback
                    ? runtime.activeServices.notificationFallback.activePopups : []
                readonly property bool anyBarPopupOpen: {
                    const list = runtime.bars.instances
                    if (!list) return false
                    for (let i = 0; i < list.length; ++i) {
                        const bar = list[i]
                        if (bar && (bar.popupOpen || bar.popupBusy)) return true
                    }
                    return false
                }
                readonly property LazyLoader notificationFallbackPopupLoader: LazyLoader {
                    active: root.settings.topBarEnabled
                        && root.settings.notificationFallbackEnabled
                        && runtime.osdScreen !== null
                        && runtime.fallbackPopups.length > 0
                        && !runtime.anyBarPopupOpen
                    component: Component {
                        PunchiNotificationPopupStack {
                            screen: runtime.osdScreen
                            popups: runtime.fallbackPopups
                            reducedMotion: root.settings.reducedMotion
                            topMargin: root.settings.topBarHeight
                            onDismissRequested: id => {
                                if (runtime.activeServices && runtime.activeServices.notificationFallback)
                                    runtime.activeServices.notificationFallback.dismissNotification(id)
                            }
                            onHoverChanged: (id, hovered) => {
                                if (runtime.activeServices && runtime.activeServices.notificationFallback)
                                    runtime.activeServices.notificationFallback.setPopupHovered(id, hovered)
                            }
                            onClearHoverRequested: () => {
                                if (runtime.activeServices && runtime.activeServices.notificationFallback)
                                    runtime.activeServices.notificationFallback.clearPopupHovers()
                            }
                            onActionRequested: (id, actionKey, sourceWindow) => {
                                if (runtime.activeServices && runtime.activeServices.notificationFallback)
                                    runtime.activeServices.notificationFallback.invokeAction(id, actionKey, sourceWindow)
                            }
                            onActivateApplicationRequested: (id, desktopEntry, appName, appIcon, appIconIsFile, resident) => {
                                if (runtime.activeServices
                                    && typeof runtime.activeServices.activateNotificationApplication === "function") {
                                    runtime.activeServices.activateNotificationApplication(
                                        desktopEntry, appName, appIcon, appIconIsFile)
                                }
                                if (!resident && runtime.activeServices && runtime.activeServices.notificationFallback)
                                    runtime.activeServices.notificationFallback.dismissNotification(id)
                            }
                        }
                    }
                }
                readonly property Variants bars: Variants {
                    id: bars
                    model: runtime.activeServices && runtime.desktopAllowed
                        ? runtime.panelScreenPolicy.activeScreens : []
                    delegate: PunchiTopBar {
                        property var modelData
                        screen: modelData
                        primaryBar: {
                            if (root.primaryScreenName.length > 0 && runtime.panelScreenPolicy.activeScreens.some(
                                    entry => entry && entry.name === root.primaryScreenName))
                                return !!(modelData && modelData.name === root.primaryScreenName)
                            return runtime.panelScreenPolicy.activeScreens.length > 0
                                && modelData === runtime.panelScreenPolicy.activeScreens[0]
                        }
                        workArea: root.workAreaFor(modelData)
                        settings: root.settings
                        services: runtime.activeServices
                        menuController: root.menuController
                        screenPolicy: runtime.panelScreenPolicy
                        memoryControl: root.effectiveMemoryControl
                        configuring: root.configuring
                        onSettingsRequested: root.settingsRequested()
                        onPanelSettingsRequested: function(section) { root.panelSettingsRequested(section) }
                    }
                }
            }
        }
    }
}
