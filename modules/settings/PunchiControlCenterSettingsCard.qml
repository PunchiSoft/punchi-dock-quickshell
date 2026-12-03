// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../config"
import "../../config/PunchiControlCenterItems.js" as PunchiControlCenterItems

PunchiSettingsCard {
    id: root
    required property PunchiShellSettings settings
    title: qsTr("Control centre sections")
    Layout.fillWidth: true
    readonly property var entries: [
        {id: "wifi", text: qsTr("Wi-Fi")},
        {id: "bluetooth", text: qsTr("Bluetooth")},
        {id: "dnd", text: qsTr("Do Not Disturb")},
        {id: "brightness", text: qsTr("Brightness")},
        {id: "volume", text: qsTr("Volume")},
        {id: "media", text: qsTr("Media")},
        {id: "storage", text: qsTr("Removable storage")}
    ]
    PunchiSettingsRow {
        Layout.fillWidth: true
        text: qsTr("Show all")
        Switch {
            objectName: "controlCenterShowAll"
            Accessible.name: qsTr("Show all control centre sections")
            checked: root.settings.controlCenterShowAll
            onToggled: root.settings.controlCenterShowAll = checked
        }
    }
    Repeater {
        model: root.entries
        delegate: PunchiSettingsRow {
            id: row
            required property var modelData
            Layout.fillWidth: true
            text: row.modelData.text
            ComboBox {
                objectName: "controlCenterMode-" + row.modelData.id
                Accessible.name: row.modelData.text
                model: [qsTr("Automatic"), qsTr("Always show"), qsTr("Never show")]
                currentIndex: PunchiControlCenterItems.modes.indexOf(
                    PunchiControlCenterItems.mode(root.settings.controlCenterItemModes, row.modelData.id))
                onActivated: function(index) {
                    const modes = Object.assign({}, root.settings.controlCenterItemModes)
                    modes[row.modelData.id] = PunchiControlCenterItems.modes[index]
                    root.settings.controlCenterItemModes = modes
                }
            }
        }
    }
}
