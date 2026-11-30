// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiScreenSelection.js" as PunchiScreenSelection

// Independent screen/desktop/activity filters for the top panel. The connector
// names and KDE ids are the same keys the dock stores, but the panel keeps its
// own selection so changing one surface never moves the other.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    property var screens: []
    property string primaryScreenName: ""
    property var runningApplications: null
    readonly property var disconnectedScreenKeys: PunchiScreenSelection.disconnectedKeys(
        root.screens, root.settings.topBarSelectedScreens)
    readonly property string fallbackScreenKey: PunchiScreenSelection.fallbackKey(
        root.screens, root.settings.topBarScreenMode, root.settings.topBarSelectedScreens,
        root.primaryScreenName)
    readonly property bool desktopData: root.runningApplications !== null
        && root.runningApplications !== undefined && root.runningApplications.available === true
    function selectionWith(list, key, selected): var {
        const next = (Array.isArray(list) ? list : []).filter(entry => entry !== key)
        if (selected && next.length < 16) next.push(key)
        return next
    }
    function screenSelected(key): bool {
        return (root.settings.topBarSelectedScreens || []).indexOf(key) >= 0
    }
    function desktopSelected(key): bool {
        return (root.settings.topBarSelectedDesktops || []).indexOf(key) >= 0
    }
    function activitySelected(key): bool {
        return (root.settings.topBarSelectedActivities || []).indexOf(key) >= 0
    }
    Layout.fillWidth: true
    title: qsTr("Screens and desktops")
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show panel on")
        showSeparator: root.settings.topBarScreenMode !== "selected"
        ComboBox {
            objectName: "topBarScreenMode"
            Accessible.name: qsTr("Show panel on")
            model: [qsTr("Follow dock"), qsTr("All screens"), qsTr("Selected screens")]
            currentIndex: root.settings.topBarScreenMode === "selected" ? 2
                : root.settings.topBarScreenMode === "all" ? 1 : 0
            onActivated: function(index) {
                root.settings.topBarScreenMode = index === 2 ? "selected"
                    : index === 1 ? "all" : "dock"
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing * 2
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.settings.topBarScreenMode === "selected"
        spacing: 0
        Label {
            text: qsTr("Screens")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            Accessible.ignored: true
        }
        Repeater {
            model: root.screens
            delegate: CheckBox {
                required property var modelData
                objectName: "topBarScreen-" + (modelData ? modelData.name : "")
                readonly property string connector: modelData ? modelData.name : ""
                text: (modelData && modelData.model ? connector + " · " + modelData.model : connector)
                    + (root.fallbackScreenKey === connector ? " · " + qsTr("Fallback") : "")
                checked: root.screenSelected(connector)
                Accessible.name: text
                onClicked: root.settings.topBarSelectedScreens = checked && root.fallbackScreenKey.length > 0
                    ? [connector] : root.selectionWith(root.settings.topBarSelectedScreens, connector, checked)
            }
        }
        Repeater {
            model: root.disconnectedScreenKeys
            delegate: CheckBox {
                required property string modelData
                objectName: "topBarScreenMissing-" + modelData
                text: modelData + " · " + qsTr("Not connected")
                checked: true
                enabled: false
                Accessible.name: text
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Desktops")
        showSeparator: root.settings.topBarDesktopMode !== "selected"
        ComboBox {
            objectName: "topBarDesktopMode"
            Accessible.name: qsTr("Show panel on virtual desktops")
            enabled: root.desktopData
            model: [qsTr("All desktops"), qsTr("Selected desktops")]
            currentIndex: root.settings.topBarDesktopMode === "selected" ? 1 : 0
            onActivated: function(index) {
                root.settings.topBarDesktopMode = index === 1 ? "selected" : "all"
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing * 2
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.settings.topBarDesktopMode === "selected"
        spacing: 0
        Repeater {
            model: root.desktopData ? root.runningApplications.virtualDesktops : []
            delegate: CheckBox {
                required property var modelData
                objectName: "topBarDesktop-" + (modelData ? modelData.id : "")
                text: modelData ? modelData.name : ""
                checked: root.desktopSelected(String(modelData ? modelData.id : ""))
                onToggled: root.settings.topBarSelectedDesktops = root.selectionWith(
                    root.settings.topBarSelectedDesktops,
                    String(modelData ? modelData.id : ""), checked)
            }
        }
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Activities")
        ComboBox {
            objectName: "topBarActivityMode"
            Accessible.name: qsTr("Show panel on activities")
            enabled: root.desktopData
            model: [qsTr("All activities"), qsTr("Selected activities")]
            currentIndex: root.settings.topBarActivityMode === "selected" ? 1 : 0
            onActivated: function(index) {
                root.settings.topBarActivityMode = index === 1 ? "selected" : "all"
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing * 2
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.settings.topBarActivityMode === "selected"
        spacing: 0
        Repeater {
            model: root.desktopData ? root.runningApplications.activities : []
            delegate: CheckBox {
                required property var modelData
                objectName: "topBarActivity-" + (modelData ? modelData.id : "")
                text: modelData ? modelData.name : ""
                checked: root.activitySelected(String(modelData ? modelData.id : ""))
                onToggled: root.settings.topBarSelectedActivities = root.selectionWith(
                    root.settings.topBarSelectedActivities,
                    String(modelData ? modelData.id : ""), checked)
            }
        }
    }
}
