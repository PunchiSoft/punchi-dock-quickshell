// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../config/PunchiScreenSelection.js" as PunchiScreenSelection

// Panel-owned screen policy. "dock" follows the dock's screen selection while
// keeping a separate stored selection for the panel itself.
QtObject {
    id: root
    required property var settings
    property var dockSettings: null
    property var connectedScreens: []
    property string primaryScreenName: ""
    readonly property string mode: root.settings.topBarScreenMode === "dock"
        ? (root.dockSettings ? root.dockSettings.screenMode : "all")
        : root.settings.topBarScreenMode
    readonly property var keys: root.settings.topBarScreenMode === "dock"
        ? (root.dockSettings ? root.dockSettings.selectedScreens : [])
        : root.settings.topBarSelectedScreens
    readonly property var activeScreens: PunchiScreenSelection.resolveScreens(
        root.connectedScreens, root.mode, root.keys, root.primaryScreenName)
    function allows(screen): bool {
        return PunchiScreenSelection.allows(screen, root.connectedScreens,
            root.mode, root.keys, root.primaryScreenName)
    }
    function isSharedEdge(screen, edge): bool {
        return PunchiScreenSelection.edgeIsShared(screen, root.connectedScreens, edge)
    }
}
