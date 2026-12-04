// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiPanelItems.js" as PunchiPanelItems

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    title: qsTr("Panel entries")
    Layout.fillWidth: true
    readonly property var entries: [
        {id: "wifi", text: qsTr("Wi-Fi")},
        {id: "bluetooth", text: qsTr("Bluetooth")},
        {id: "dnd", text: qsTr("Do Not Disturb")},
        {id: "brightness", text: qsTr("Brightness")},
        {id: "volume", text: qsTr("Volume")},
        {id: "media", text: qsTr("Media")},
        {id: "storage", text: qsTr("Removable storage")},
        {id: "clipboard", text: qsTr("Clipboard")},
        {id: "energy", text: qsTr("Power and battery")}
    ]
    readonly property var modeLabels: [
        qsTr("Automatic"),
        qsTr("Always show"),
        qsTr("Only in control centre")
    ]
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Design")
        ComboBox {
            objectName: "controlCenterLayout"
            Accessible.name: qsTr("Control centre design")
            model: [qsTr("A · Compact"), qsTr("B · Split")]
            currentIndex: root.settings && root.settings.controlCenterLayout === "split" ? 1 : 0
            onActivated: function(index) {
                if (root.settings)
                    root.settings.controlCenterLayout = index === 1 ? "split" : "compact"
            }
        }
    }
    PunchiControlCenterDesignPreview {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        split: !!(root.settings && root.settings.controlCenterLayout === "split")
    }
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show all")
        Switch {
            objectName: "controlCenterShowAll"
            Accessible.name: qsTr("Show all panel entries")
            checked: !!(root.settings && root.settings.panelShowAll)
            onToggled: if (root.settings) root.settings.panelShowAll = checked
        }
    }
    Rectangle {
        objectName: "controlCenterShowAllNotice"
        visible: !!(root.settings && root.settings.panelShowAll)
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        implicitHeight: showAllNoticeLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.12)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.35)
        Label {
            id: showAllNoticeLabel
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            text: qsTr("Show all is overriding individual placement in the panel. Saved options below are preserved.")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.textColor
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
    }
    Repeater {
        model: root.entries
        delegate: PunchiSettingsSegmentedSelector {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            text: row.modelData.text
            controlObjectName: "controlCenterMode-" + row.modelData.id
            options: root.modeLabels
            mutedOverride: !!(root.settings && root.settings.panelShowAll)
            showSeparator: row.index + 1 < root.entries.length
            currentIndex: PunchiPanelItems.modes.indexOf(
                PunchiPanelItems.mode(root.settings ? root.settings.panelItemModes : ({}), row.modelData.id))
            onActivated: function(index) {
                if (!root.settings) return
                const modes = Object.assign({}, root.settings.panelItemModes)
                modes[row.modelData.id] = PunchiPanelItems.modes[index]
                root.settings.panelItemModes = modes
            }
        }
    }
}
