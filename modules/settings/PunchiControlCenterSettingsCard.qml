// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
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
        text: qsTr("Design")
        ComboBox {
            objectName: "controlCenterLayout"
            Accessible.name: qsTr("Control centre design")
            model: [qsTr("A · Compact"), qsTr("B · Split")]
            currentIndex: root.settings.controlCenterLayout === "split" ? 1 : 0
            onActivated: function(index) {
                root.settings.controlCenterLayout = index === 1 ? "split" : "compact"
            }
        }
    }
    Rectangle {
        objectName: "controlCenterLayoutPreview"
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        implicitHeight: Kirigami.Units.gridUnit * 4
        color: Kirigami.Theme.backgroundColor
        border.color: Kirigami.Theme.disabledTextColor
        radius: Kirigami.Units.cornerRadius
        Accessible.role: Accessible.StaticText
        Accessible.name: root.settings.controlCenterLayout === "split"
            ? qsTr("Split design preview") : qsTr("Compact design preview")
        RowLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            Label {
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: qsTr("Controls")
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Rectangle {
                visible: root.settings.controlCenterLayout === "split"
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: Kirigami.Theme.disabledTextColor
            }
            Label {
                visible: root.settings.controlCenterLayout === "split"
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: qsTr("Utilities")
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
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
