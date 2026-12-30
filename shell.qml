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
    // Suppress Quickshell's reload popup only after a successful reload; failed
    // reloads still show their error.
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
    }
    PunchiShellSettings {
        id: shellSettings
        panelMode: Quickshell.env("PUNCHI_DOCK_MODE") || "overlay"
    }
    PunchiDockServices {
        id: dockServices
        settings: shellSettings
        sessionActionsRequested: shellSettings.topBarEnabled
            || menuCoordinator.openScreenKey.length > 0 || menuCoordinator.mappedScreenKey.length > 0
    }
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
    // The global shortcut shares the dock button's menu owner and screen policy.
    PunchiMenuShortcutService {
        id: menuShortcut
        settings: shellSettings
        settingsReady: settingsStore.ready
        menuController: menuCoordinator
        screenPolicy: dockScreenPolicy
        screenInfo: nativeScreens
        windowVisibility: dockServices.runningApplications ? dockServices.runningApplications.visibilityState : null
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
                    runningApplications: dockServices.runningApplications
                }
            }
        }
    }
    // Mount the optional top panel runtime only while topBarEnabled is active.
    PunchiTopBarHost {
        id: topBarHost
        settings: shellSettings
        sharedDistribution: dockServices.distribution
        sharedApplicationCatalog: dockServices.applicationCatalog
        updateNotice: dockServices.updateNotice
        sharedSessionActions: dockServices.sessionActions
        memoryControl: dockServices.runtimeMemory
        dockWindows: dockInstances.instances
        menuController: menuCoordinator
        screens: Quickshell.screens
        runningApplications: dockServices.runningApplications
        primaryScreenName: nativeScreens.primaryName
        configuring: settingsWindow.visible
        onSettingsRequested: settingsWindow.open(); onPanelSettingsRequested: function(section) { settingsWindow.openPanelSection(section) }
    }
    Variants {
        id: dockInstances
        model: Quickshell.screens
        delegate: PunchiDock {
            property var modelData
            services: dockServices
            screenPolicy: dockScreenPolicy
            desktopPolicy: dockDesktopPolicy
            screen: modelData; topReserve: topBarHost.reserveFor(modelData)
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
        systemTray: topBarHost.trayService
        tilingEditor: nativeTilingEditor; minimizeEffectController: dockServices.minimizeEffects; radialSwitcher: dockServices.radialSwitcher; radialShortcutHints: dockServices.radialShortcutHints; kdeTools: dockServices.kdeTools; memoryControl: dockServices.runtimeMemory
    }
}
