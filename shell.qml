// SPDX-License-Identifier: GPL-3.0-or-later
//@ pragma UseQApplication
//@ pragma RespectSystemStyle
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import "config"
import Punchi.Kde as Native
import "modules/dock"
import "modules/menu"
import "modules/settings"
import "modules/topbar"
import "services"

ShellRoot {
    // Quickshell's reload popup loads its own wrapper components, which log
    // Qt property-cache warnings on this Qt version. Reload outcomes are
    // recorded in the log; only a successful reload suppresses the popup, so a
    // failed reload still shows its error.
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
    }
    PunchiShellSettings {
        id: shellSettings
        panelMode: Quickshell.env("PUNCHI_DOCK_MODE") || "overlay"
    }
    // One catalog, window backend and update tracker serve every dock window.
    PunchiDockServices { id: dockServices; settings: shellSettings }
    // One owner decides which screen holds the fullscreen menu, so the
    // dock item, the IPC commands and the surfaces never disagree.
    PunchiMenuController { id: menuCoordinator }
    Native.ScreenInfo { id: nativeScreens }
    Native.KWinTilingEditor { id: nativeTilingEditor }
    PunchiScreenPolicy {
        id: dockScreenPolicy
        settings: shellSettings
        connectedScreens: Quickshell.screens
        primaryScreenName: nativeScreens.primaryName
    }
    // The dock button and the global shortcut share the same menu owner. The
    // shortcut resolves the pointer screen against this policy and falls back
    // to the last used, selected or primary screen.
    PunchiMenuShortcutService {
        id: menuShortcut
        settings: shellSettings
        settingsReady: settingsStore.ready
        menuController: menuCoordinator
        screenPolicy: dockScreenPolicy
        screenInfo: nativeScreens
    }
    PunchiVirtualDesktopPolicy {
        id: dockDesktopPolicy
        settings: shellSettings
        runningApplications: dockServices.runningApplications
    }
    // One menu surface per screen, kept through the closing fade.
    Variants {
        id: menuWindows
        model: Quickshell.screens
        delegate: LazyLoader {
            id: menuLoader
            property var modelData
            active: menuCoordinator.isOpen(modelData.name)
                || menuCoordinator.isMapped(modelData.name)
            component: Component {
                PunchiMenuWindow {
                    screen: menuLoader.modelData
                    settings: shellSettings
                    menuController: menuCoordinator
                    applications: dockServices.catalog
                    distribution: dockServices.distribution
                    sessionActions: dockServices.sessionActions
                    memoryControl: dockServices.runtimeMemory
                }
            }
        }
    }
    // Mount the optional top panel runtime only while topBarEnabled is active.
    PunchiTopBarHost {
        settings: shellSettings
        sharedDistribution: dockServices.distribution
        sharedApplicationCatalog: dockServices.applicationCatalog
        updateNotice: dockServices.updateNotice
        sharedSessionActions: dockServices.sessionActions
        memoryControl: dockServices.runtimeMemory
        // The dock instances reserve their edges; the top bar passes that
        // usable rect to the control-centre popup. The bar's own reserve is its
        // anchor and is not counted twice.
        dockWindows: dockInstances.instances
        menuController: menuCoordinator
        screens: Quickshell.screens
        runningApplications: dockServices.runningApplications
        primaryScreenName: nativeScreens.primaryName
        configuring: settingsWindow.visible
        onSettingsRequested: settingsWindow.open()
    }
    Variants {
        id: dockInstances
        model: Quickshell.screens
        delegate: PunchiDock {
            property var modelData
            services: dockServices
            screenPolicy: dockScreenPolicy
            desktopPolicy: dockDesktopPolicy
            screen: modelData
            configuring: settingsWindow.visible
            menuOpen: shellSettings.menuShowDock && menuCoordinator.isOpen(modelData.name)
            menuMapped: shellSettings.menuShowDock && menuCoordinator.isMapped(modelData.name)
            menuCovered: !shellSettings.menuShowDock && menuCoordinator.isMapped(modelData.name)
            onSettingsRequested: settingsWindow.open()
            onMenuDismissRequested: menuCoordinator.close()
            onMenuRequested: function(screenKey) { menuCoordinator.toggle(screenKey) }
        }
    }
    PunchiDockIpc {
        docks: dockInstances.instances
        menuController: menuCoordinator
        settings: shellSettings
        primaryScreenName: dockScreenPolicy.primaryScreenName
        onSettingsRequested: settingsWindow.open()
    }
    PunchiSettingsStore { id: settingsStore; settings: shellSettings }
    PunchiAutostartService { id: autostartService }
    PunchiLicenseDocument { id: licenseDocument }
    PunchiSettingsWindow {
        id: settingsWindow
        settings: shellSettings
        applicationCatalog: dockServices.applicationCatalog
        autostart: autostartService
        license: licenseDocument
        recentApplications: dockServices.recentApplications
        updates: dockServices.updateNotice
        screens: Quickshell.screens
        primaryScreenName: nativeScreens.primaryName
        runningApplications: dockServices.runningApplications
        tilingEditor: nativeTilingEditor
    }
}
