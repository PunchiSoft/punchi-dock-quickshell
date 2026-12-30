// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiTrayItems.js" as PunchiTrayItems

// Master toggle and per-application visibility policy for third-party SNI
// tray items (plus Discover updates notifier) in Settings -> Panel -> System tray.
PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    property var systemTray: null
    objectName: "topBarTrayAppsCard"
    Layout.fillWidth: true
    title: qsTr("Third-party applications")

    readonly property bool trayEnabled: !!(root.settings && root.settings.topBarThirdPartyTrayEnabled)
    readonly property var modeLabels: [
        qsTr("Automatic"),
        qsTr("Always show"),
        qsTr("Always hidden")
    ]
    readonly property var sourceModel: root.systemTray
        ? (root.systemTray.allItems || root.systemTray.items) : null
    property int modelRevision: 0
    readonly property var trayApps: {
        void(root.modelRevision)
        const byKey = {}
        const count = liveTrayCollector.count
        for (let row = 0; row < count; ++row) {
            const entry = liveTrayCollector.objectAt(row) as PunchiLiveTrayEntry
            if (!entry) continue
            const appKey = PunchiTrayItems.normalizeKey(entry.itemId, entry.title, entry.toolTipTitle)
            if (appKey.length === 0) continue
            const rawToolTip = entry.toolTipTitle.trim()
            const rawTitle = entry.title.trim()
            const rawId = entry.itemId.trim()
            const label = rawTitle.length > 0 && !/^:\d+\.\d+$/.test(rawTitle)
                ? rawTitle
                : (rawToolTip.length > 0 ? rawToolTip : (rawId.length > 0 ? rawId : appKey))
            const icon = entry.iconSource.length > 0
                ? entry.iconSource
                : (appKey === "org.kde.discovernotifier"
                    ? "system-software-update" : "application-x-executable")
            byKey[appKey] = {appKey: appKey, label: label, iconSource: icon}
        }
        const saved = root.settings && root.settings.topBarTrayItemModes
            ? root.settings.topBarTrayItemModes : ({})
        for (const savedKey of Object.keys(saved)) {
            if (!PunchiTrayItems.validKey(savedKey)) continue
            if (!Object.prototype.hasOwnProperty.call(byKey, savedKey)) {
                const label = savedKey === "org.kde.discovernotifier"
                    ? qsTr("Updates (Discover)") : savedKey
                const icon = savedKey === "org.kde.discovernotifier"
                    ? "system-software-update" : "application-x-executable"
                byKey[savedKey] = {appKey: savedKey, label: label, iconSource: icon}
            }
        }
        return Object.keys(byKey).sort().map(key => byKey[key])
    }
    readonly property bool hasOverrides: !!(root.settings && root.settings.topBarTrayItemModes
        && Object.keys(root.settings.topBarTrayItemModes).length > 0)

    component PunchiLiveTrayEntry: QtObject {
        required property var model
        readonly property string itemId: model && model.itemId !== undefined ? String(model.itemId) : ""
        readonly property string title: model && model.title !== undefined ? String(model.title) : ""
        readonly property string toolTipTitle: model && model.toolTipTitle !== undefined
            ? String(model.toolTipTitle) : ""
        readonly property string iconSource: model && model.iconSource !== undefined
            ? String(model.iconSource) : ""
        onItemIdChanged: root.modelRevision += 1
        onTitleChanged: root.modelRevision += 1
        onToolTipTitleChanged: root.modelRevision += 1
        onIconSourceChanged: root.modelRevision += 1
    }

    Instantiator {
        id: liveTrayCollector
        model: root.sourceModel
        delegate: PunchiLiveTrayEntry {}
        onObjectAdded: root.modelRevision += 1
        onObjectRemoved: root.modelRevision += 1
    }

    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show third-party system tray apps")
        showSeparator: root.trayEnabled && root.trayApps.length > 0
        Switch {
            id: thirdPartySwitch
            objectName: "topBarThirdPartyTrayEnabled"
            Accessible.name: qsTr("Show third-party system tray apps")
            checked: root.trayEnabled
            onCheckedChanged: if (root.settings) root.settings.topBarThirdPartyTrayEnabled = checked
        }
    }

    Label {
        objectName: "topBarTrayAppsDisabledNotice"
        visible: !root.trayEnabled
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: qsTr("Enable \"Show third-party system tray apps\" above to display and manage tray applications.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    Label {
        objectName: "topBarTrayAppsEmpty"
        visible: root.trayEnabled && root.trayApps.length === 0
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        text: qsTr("No tray applications are registered right now. Running apps appear here so you can pin or hide them individually.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    Repeater {
        model: root.trayEnabled ? root.trayApps : []
        delegate: PunchiSettingsSegmentedSelector {
            id: appRow
            required property var modelData
            required property int index
            Layout.fillWidth: true
            text: appRow.modelData.label
            iconSource: appRow.modelData.iconSource
            controlObjectName: "topBarTrayMode-" + appRow.modelData.appKey
            options: root.modeLabels
            showSeparator: appRow.index + 1 < root.trayApps.length || root.hasOverrides
            currentIndex: PunchiTrayItems.modes.indexOf(
                PunchiTrayItems.mode(root.settings ? root.settings.topBarTrayItemModes : ({}),
                    appRow.modelData.appKey))
            toolTipText: currentIndex === 2
                ? qsTr("This icon may appear temporarily when you need to take an important action.")
                : ""
            onActivated: function(optionIndex) {
                if (root.settings) {
                    root.settings.setTopBarTrayItemMode(
                        appRow.modelData.appKey, PunchiTrayItems.modes[optionIndex])
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.trayEnabled && root.hasOverrides

        Item { Layout.fillWidth: true }
        Button {
            objectName: "topBarTrayModesReset"
            text: qsTr("Reset all to automatic")
            Accessible.name: qsTr("Reset all tray application visibility overrides to automatic")
            onClicked: if (root.settings) root.settings.topBarTrayItemModes = ({})
        }
    }
}
