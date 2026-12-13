// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../config"
import "../../config/PunchiControlCenterGeometry.js" as PunchiControlCenterGeometry
import "../../services"

// Composition of the optional top panel and its panel-owned screen/desktop
// filters. Keeping it out of shell.qml leaves the shell as a pure mount point.
Item {
    id: root
    required property PunchiShellSettings settings
    required property var services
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
    readonly property var instances: bars.instances
    readonly property bool desktopAllowed: desktopPolicy.allowed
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
    visible: false
    width: 0
    height: 0
    PunchiPanelScreenPolicy {
        id: panelScreenPolicy
        settings: root.settings
        dockSettings: root.settings
        connectedScreens: root.screens
        primaryScreenName: root.primaryScreenName
    }
    PunchiPanelDesktopPolicy {
        id: desktopPolicy
        settings: root.settings
        runningApplications: root.runningApplications
    }
    Variants {
        id: bars
        model: root.settings.topBarEnabled && desktopPolicy.allowed
            ? panelScreenPolicy.activeScreens : []
        delegate: PunchiTopBar {
            property var modelData
            screen: modelData
            primaryBar: {
                if (root.primaryScreenName.length > 0 && panelScreenPolicy.activeScreens.some(
                        entry => entry && entry.name === root.primaryScreenName))
                    return !!(modelData && modelData.name === root.primaryScreenName)
                return panelScreenPolicy.activeScreens.length > 0
                    && modelData === panelScreenPolicy.activeScreens[0]
            }
            workArea: root.workAreaFor(modelData)
            settings: root.settings
            services: root.services
            menuController: root.menuController
            screenPolicy: panelScreenPolicy
            configuring: root.configuring
            onSettingsRequested: root.settingsRequested()
        }
    }
}
