// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiScreenSelection.js" as PunchiScreenSelection

// Dock-specific settings page (appearance, recent apps, and screen/desktop
// placement), separated from app-wide General preferences.
ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    property var recentApplications: null
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null

    readonly property var disconnectedScreenKeys: PunchiScreenSelection.disconnectedKeys(
        root.screens, root.settings.selectedScreens)
    readonly property string fallbackScreenKey: PunchiScreenSelection.fallbackKey(
        root.screens, root.settings.screenMode, root.settings.selectedScreens,
        root.primaryScreenName)
    readonly property bool screenPlacementVisible: PunchiScreenSelection.showsScreenPlacement(
        root.screens, root.settings.screenMode, root.settings.selectedScreens,
        root.primaryScreenName)

    spacing: Kirigami.Units.largeSpacing

    function focusFirst(): void {
        appearanceSettings.focusVisibility()
    }

    PunchiDockAppearanceSettings {
        id: appearanceSettings
        settings: root.settings
    }
    PunchiDockWindowPreviewsSettings {
        settings: root.settings
    }
    PunchiDockRecentApplicationsSettings {
        settings: root.settings
        recentApplications: root.recentApplications
    }
    PunchiDockPlacementSettings {
        settings: root.settings
        screens: root.screens
        primaryScreenName: root.primaryScreenName
        runningApplications: root.runningApplications
        disconnectedScreenKeys: root.disconnectedScreenKeys
        fallbackScreenKey: root.fallbackScreenKey
        screenPlacementVisible: root.screenPlacementVisible
    }
}
