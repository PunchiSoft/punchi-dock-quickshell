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
    PunchiMenuController { id: menuController }
    Native.ScreenInfo { id: screenInfo }
    Native.KWinTilingEditor { id: tilingEditor }
    PunchiScreenPolicy {
        id: screenPolicy
        settings: shellSettings
        connectedScreens: Quickshell.screens
        primaryScreenName: screenInfo.primaryName
    }
    // The dock button and the global shortcut share the same menu owner. The
    // shortcut resolves the pointer screen against this policy and falls back
    // to the last used, selected or primary screen.
    PunchiMenuShortcutService {
        id: menuShortcut
        settings: shellSettings
        settingsReady: settingsStore.ready
        menuController: menuController
        screenPolicy: screenPolicy
        screenInfo: screenInfo
    }
    PunchiVirtualDesktopPolicy {
        id: desktopPolicy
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
            active: menuController.isOpen(modelData.name)
                || menuController.isMapped(modelData.name)
            component: Component {
                PunchiMenuWindow {
                    screen: menuLoader.modelData
                    settings: shellSettings
                    menuController: menuController
                    applications: dockServices.catalog
                    distribution: dockServices.distribution
                    sessionActions: topBarServices.sessionActions
                }
            }
        }
    }
    // Mount one optional top panel per allowed screen.
    PunchiTopBarServices {
        id: topBarServices
        settings: shellSettings; sharedDistribution: dockServices.distribution
        sharedApplicationCatalog: dockServices.applicationCatalog
        runningApplications: dockServices.runningApplications; updateNotice: dockServices.updateNotice
    }
    PunchiTopBarHost {
        settings: shellSettings
        services: topBarServices
        // The dock instances reserve their edges; the top bar passes that
        // usable rect to the control-centre popup. The bar's own reserve is its
        // anchor and is not counted twice.
        dockWindows: dockWindows.instances
        menuController: menuController
        screens: Quickshell.screens
        runningApplications: dockServices.runningApplications
        primaryScreenName: screenInfo.primaryName
        configuring: settingsWindow.visible
        onSettingsRequested: settingsWindow.open()
    }
    Variants {
        id: dockWindows
        model: Quickshell.screens
        delegate: PunchiDock {
            property var modelData
            services: dockServices
            screenPolicy: screenPolicy
            desktopPolicy: desktopPolicy
            screen: modelData
            configuring: settingsWindow.visible
            menuOpen: shellSettings.menuShowDock && menuController.isOpen(modelData.name)
            menuMapped: shellSettings.menuShowDock && menuController.isMapped(modelData.name)
            menuCovered: !shellSettings.menuShowDock && menuController.isMapped(modelData.name)
            onSettingsRequested: settingsWindow.open()
            onMenuDismissRequested: menuController.close()
            onMenuRequested: function(screenKey) { menuController.toggle(screenKey) }
        }
    }
    PunchiDockIpc {
        docks: dockWindows.instances
        menuController: menuController
        settings: shellSettings
        primaryScreenName: screenPolicy.primaryScreenName
        onSettingsRequested: settingsWindow.open()
    }
    PunchiSettingsStore { id: settingsStore; settings: shellSettings }
    PunchiAutostartService { id: autostart }
    PunchiLicenseDocument { id: licenseDocument }
    PunchiSettingsWindow {
        id: settingsWindow
        settings: shellSettings
        applicationCatalog: dockServices.applicationCatalog
        autostart: autostart
        license: licenseDocument
        recentApplications: dockServices.recentApplications
        updates: dockServices.updateNotice
        screens: Quickshell.screens
        primaryScreenName: screenInfo.primaryName
        runningApplications: dockServices.runningApplications
        tilingEditor: tilingEditor
    }
}
