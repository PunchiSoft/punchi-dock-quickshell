// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Punchi.Kde as Native
import "../../config"
import "../../adapters/kde"
import "../../config/PunchiRecentPresentation.js" as PunchiRecentPresentation
import "../../services"

// Data and coordination shared by every dock window. One instance serves all
// screens, so the window backend, the desktop-entry catalog and the update
// tracker are never duplicated per monitor.
Scope {
    id: root
    required property PunchiShellSettings settings
    property bool sessionActionsRequested: false

    readonly property alias catalog: availableApps
    readonly property alias applicationCatalog: itemCatalog
    readonly property alias trashState: trashState
    readonly property alias runningApplications: runningApps
    readonly property alias updateNotice: updateNotice
    readonly property alias recentApplications: recentApplications
    readonly property alias dockItems: dockItems
    readonly property alias minimizeEffects: minimizeEffects
    readonly property alias clipboard: clipboard
    readonly property alias distribution: distributionInfo
    readonly property alias sessionActions: sessionActions
    readonly property alias runtimeMemory: runtimeMemory

    PunchiApplicationCatalog { id: availableApps }
    Native.DockItemCatalog {
        id: itemCatalog
        applications: availableApps
        containers: root.settings.containers
        downloadsTitle: qsTr("Downloads")
        trashTitle: qsTr("Trash")
        trashIconName: root.trashState.hasItems ? "user-trash-full" : "user-trash"
    }
    Native.TrashState { id: trashState }
    // Keep the pinned containers' root folders listed in the background, so
    // opening one fills at once from KIO's directory cache. Listing starts a
    // few seconds after launch, once the saved settings have replaced the
    // defaults; later container edits update the held folders.
    Native.FolderPrefetch {
        active: true
        containers: root.settings.pinnedIds
            .map(appId => root.settings.container(appId))
            .filter(entry => !!entry)
    }
    PunchiRunningApplications { id: runningApps; catalog: availableApps }
    PunchiUpdateNotice { id: updateNotice; settings: root.settings; catalog: availableApps }
    PunchiPinnedApplications {
        id: fixtureModel
        catalog: itemCatalog
        pinnedIds: root.settings.pinnedIds
        iconOverrides: root.settings.iconOverrides
    }
    PunchiRecentApplications {
        id: recentApplications
        settings: root.settings
        catalog: itemCatalog
        runningDesktopIds: runningApps.desktopIds
    }
    Native.DockApplicationsModel {
        id: dockItems
        // The menu leads the dock by default. The leader reports no title when
        // the user removes it from the dock; the setting restores it.
        leadingTitle: root.settings.menuShowDockButton ? qsTr("Menu") : ""
        leadingIcon: root.settings.menuShowDockButton ? "start-here-kde" : ""
        pinned: fixtureModel
        catalog: itemCatalog
        recent: recentApplications.selection
        // The history joins the row as one container item, or as the resolved
        // rows themselves; the selection model feeds the container popup.
        recentContainer: root.settings.recentApplicationsPresentation === "container"
        recentContainerTitle: qsTr("Recent applications")
        recentContainerIcon: PunchiRecentPresentation.containerIcon
        // The optional filter keeps pinned items visible while running markers
        // and transient rows follow the active desktop and activity.
        runningDesktopIds: runningApps.available
            ? (root.settings.runningMarkersFollowDesktop ? runningApps.currentDesktopIds : runningApps.desktopIds)
            : []
        runningApplications: runningApps.available
            ? (root.settings.runningMarkersFollowDesktop
                ? runningApps.currentDesktopApplications : runningApps.applicationEntries)
            : []
    }
    Native.KWinMinimizeEffectController { id: minimizeEffects }
    PunchiClipboardService { id: clipboard }
    PunchiDistributionInfo { id: distributionInfo }
    // Load the KDE session adapter only for consumers that expose its actions.
    readonly property var sessionProvider: sessionLoader.item
    LazyLoader {
        id: sessionLoader
        active: root.sessionActionsRequested
        source: "../../adapters/kde/PunchiSessionManagementAdapter.qml"
    }
    PunchiSessionActionService {
        id: sessionActions
        provider: root.sessionProvider
    }
    Native.RuntimeMemoryControl { id: runtimeMemory }
}
