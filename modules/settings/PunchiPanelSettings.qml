// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// Panel settings category organizing top-panel chrome, system tray indicators
// and apps, control-centre layout, and clock/dashboard preferences into four tabs.
ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null
    property var systemTray: null
    property var applicationCatalog: null
    spacing: Kirigami.Units.largeSpacing

    function selectTab(index: int): void {
        if (index >= 0 && index < panelTabs.count) panelTabs.currentIndex = index
    }
    function focusFirst(): void {
        if (panelTabs.currentIndex === 1) systemTrayCard.focusFirst()
        else if (panelTabs.currentIndex === 2) controlCenterCard.focusFirst()
        else if (panelTabs.currentIndex === 3) clockCard.focusFirst()
        else topBarCard.focusFirst()
    }
    function focusSection(section: string): Item {
        if (panelTabs.currentIndex === 3 && section === "media")
            return dashboardCard.focusMediaArtwork()
        if (panelTabs.currentIndex === 3 && section === "dashboard")
            return dashboardCard.focusWeatherUnit()
        focusFirst()
        return null
    }
    function revealAnchorForSection(section: string): Item {
        if (panelTabs.currentIndex === 3 && section === "media")
            return dashboardCard.mediaHeading
        if (panelTabs.currentIndex === 3 && section === "dashboard")
            return dashboardCard
        return null
    }

    TabBar {
        id: panelTabs
        objectName: "panelSettingsTabs"
        implicitWidth: 0
        Layout.fillWidth: true
        Accessible.name: qsTr("Panel sections")
        TabButton {
            id: topBarTab
            objectName: "panelTopBarTab"
            text: qsTr("Top panel")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        TabButton {
            id: systemTrayTab
            objectName: "panelSystemTrayTab"
            text: qsTr("System tray")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        TabButton {
            id: controlCenterTab
            objectName: "panelControlCenterTab"
            text: qsTr("Control centre")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        TabButton {
            id: dashboardTab
            objectName: "panelDashboardTab"
            text: qsTr("Clock & Dashboard")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
    }

    StackLayout {
        id: tabContent
        objectName: "panelSettingsStack"
        Layout.fillWidth: true
        currentIndex: panelTabs.currentIndex
        implicitHeight: currentIndex === 1
            ? systemTrayTabPage.implicitHeight
            : (currentIndex === 2
                ? controlCenterTabPage.implicitHeight
                : (currentIndex === 3
                    ? dashboardTabPage.implicitHeight
                    : topBarTabPage.implicitHeight))

        ColumnLayout {
            id: topBarTabPage
            objectName: "panelTopBarTabPage"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PunchiTopBarSettingsCard {
                id: topBarCard
                settings: root.settings
            }
            PunchiTopBarPlacementSettings {
                settings: root.settings
                screens: root.screens
                primaryScreenName: root.primaryScreenName
                runningApplications: root.runningApplications
            }
            Item { Layout.fillHeight: true }
        }

        ColumnLayout {
            id: systemTrayTabPage
            objectName: "panelSystemTrayTabPage"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PunchiTrayBehaviorSettingsCard {
                settings: root.settings
            }
            PunchiSystemTraySettingsCard {
                id: systemTrayCard
                settings: root.settings
            }
            PunchiTopBarTraySettingsCard {
                id: topBarTrayCard
                settings: root.settings
                systemTray: root.systemTray
            }
            Item { Layout.fillHeight: true }
        }

        ColumnLayout {
            id: controlCenterTabPage
            objectName: "panelControlCenterTabPage"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PunchiControlCenterSettingsCard {
                id: controlCenterCard
                settings: root.settings
                applicationCatalog: root.applicationCatalog
            }
            Item { Layout.fillHeight: true }
        }

        ColumnLayout {
            id: dashboardTabPage
            objectName: "panelDashboardTabPage"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PunchiClockSettingsCard {
                id: clockCard
                settings: root.settings
            }
            PunchiDashboardSettingsCard {
                id: dashboardCard
                settings: root.settings
            }
            Item { Layout.fillHeight: true }
        }
    }
}
