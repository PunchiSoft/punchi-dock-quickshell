// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"

// Panel settings category separating top-panel configuration from
// control-centre layout and entry preferences into dedicated tabs.
ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null
    property var systemTray: null
    property var applicationCatalog: null
    spacing: Kirigami.Units.largeSpacing

    function focusFirst(): void {
        if (panelTabs.currentIndex === 1) controlCenterCard.focusFirst()
        else if (panelTabs.currentIndex === 2) dashboardCard.focusFirst()
        else topBarCard.focusFirst()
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
            width: panelTabs.availableWidth / 3
            text: qsTr("Top panel")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        TabButton {
            id: controlCenterTab
            objectName: "panelControlCenterTab"
            width: panelTabs.availableWidth / 3
            text: qsTr("Control centre")
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        TabButton {
            id: dashboardTab
            objectName: "panelDashboardTab"
            width: panelTabs.availableWidth / 3
            text: qsTr("Dashboard")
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
            ? controlCenterTabPage.implicitHeight
            : (currentIndex === 2 ? dashboardTabPage.implicitHeight : topBarTabPage.implicitHeight)

        ColumnLayout {
            id: topBarTabPage
            objectName: "panelTopBarTabPage"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PunchiTopBarSettingsCard {
                id: topBarCard
                settings: root.settings
            }
            PunchiTopBarTraySettingsCard {
                id: topBarTrayCard
                settings: root.settings
                systemTray: root.systemTray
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

            PunchiDashboardSettingsCard {
                id: dashboardCard
                settings: root.settings
            }
            Item { Layout.fillHeight: true }
        }
    }
}
