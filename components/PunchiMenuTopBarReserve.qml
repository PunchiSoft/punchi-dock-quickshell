// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../config/PunchiPanelLayers.js" as PunchiPanelLayers

// The menu reads the live top-bar state published by the bar instance on the
// same screen. Global settings alone cannot tell whether that bar is currently
// visible (for example while it waits for a menu transition or a dodge state).
QtObject {
    id: root
    required property var menuController
    property string screenKey: ""
    property bool topBarOverMenu: false
    readonly property int revision: root.menuController
        ? root.menuController.topBarRevision : 0
    readonly property bool topBarVisible: {
        const revision = root.revision
        return root.menuController && root.screenKey.length > 0
            && root.menuController.topBarVisible(root.screenKey)
    }
    readonly property int effectiveHeight: {
        const revision = root.revision
        return root.menuController && root.screenKey.length > 0
            ? root.menuController.topBarEffectiveHeight(root.screenKey) : 0
    }
    // Zero while the bar is hidden; equal to the live effective height once it
    // is visible over the menu.
    readonly property real reserve: {
        const revision = root.revision
        return root.topBarOverMenu && root.topBarVisible
            ? PunchiPanelLayers.menuTopReserve(true, true, root.effectiveHeight) : 0
    }
}
