// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// App-wide General settings page: startup, shared system updates, and motion.
// Dock-only controls live in PunchiDockSettingsPage.
ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    property var autostart: null
    property var updates: null

    spacing: Kirigami.Units.largeSpacing

    function focusFirst(): void {
        if (!startupSettings.focusFirst())
            updatesSettings.focusFirst()
    }

    PunchiDockStartupSettings {
        id: startupSettings
        autostart: root.autostart
    }
    PunchiDockLanguageSettings {
        settings: root.settings
    }
    PunchiDockUpdatesSettings {
        id: updatesSettings
        settings: root.settings
        updates: root.updates
    }
    PunchiDockMotionSettings {
        settings: root.settings
    }
    PunchiDockNoticesSettings {
        settings: root.settings
    }
}
