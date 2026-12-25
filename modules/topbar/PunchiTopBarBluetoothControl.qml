// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Bluetooth radio switch. Adapter presence, power and the blocked state come
// from the provider; pairing and discovery stay in KDE.
ColumnLayout {
    id: root
    property var control: null
    property bool compact: false
    property bool sectionEmphasis: false
    readonly property bool primaryFocused: row.primaryFocused
    readonly property bool primaryPressed: row.primaryPressed
    objectName: "topBarBluetoothControl"
    signal settingsRequested()
    signal detailsRequested()
    spacing: Kirigami.Units.smallSpacing
    signal pairRequested()
    function focusFirst(): void { toggle.forceActiveFocus(Qt.PopupFocusReason) }
    function focusDetails(): void { row.focusDetails() }
    function syncChecked(): void {
        if (root.control) toggle.checked = root.control.powered
    }
    Component.onCompleted: syncChecked()
    onControlChanged: syncChecked()
    PunchiTopBarControlRow {
        id: row
        iconName: root.control ? root.control.iconName : "network-bluetooth-inactive"
        title: qsTr("Bluetooth")
        statusText: root.control ? root.control.statusText : qsTr("Unavailable")
        statusActive: root.control !== null && root.control.powered
        compact: root.compact
        sectionEmphasis: root.sectionEmphasis
        detailsName: qsTr("Bluetooth details")
        onDetailsRequested: root.detailsRequested()
        ToolButton {
            id: bluetoothPairButton
            objectName: "topBarBluetoothPair"
            PunchiPointerCursor {}
            text: root.compact ? "" : qsTr("Pair")
            icon.name: root.compact ? "preferences-system-bluetooth" : ""
            icon.width: root.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
            icon.height: root.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
            padding: root.compact ? 0 : Kirigami.Units.smallSpacing
            font: Kirigami.Theme.smallFont
            visible: root.control !== null && root.control.powered
            enabled: visible && !root.control.blocked
            Accessible.name: qsTr("Pair Bluetooth device")
            onClicked: root.pairRequested()
            PunchiBalloonTooltip {
                objectName: "topBarBluetoothPairTooltip"
                targetItem: bluetoothPairButton
                text: bluetoothPairButton.Accessible.name
                textFormat: Text.PlainText
                visible: root.compact && bluetoothPairButton.hovered && !bluetoothPairButton.pressed
            }
        }
        ToolButton {
            id: bluetoothSettingsButton
            objectName: "topBarBluetoothSettings"
            PunchiPointerCursor {}
            icon.name: "settings-configure"
            icon.width: root.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
            icon.height: root.compact ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.smallMedium
            padding: root.compact ? 0 : Kirigami.Units.smallSpacing
            Accessible.name: qsTr("Bluetooth settings")
            onClicked: root.settingsRequested()
            PunchiBalloonTooltip {
                objectName: "topBarBluetoothSettingsTooltip"
                targetItem: bluetoothSettingsButton
                text: bluetoothSettingsButton.Accessible.name
                textFormat: Text.PlainText
                visible: bluetoothSettingsButton.hovered && !bluetoothSettingsButton.pressed
            }
        }
        Switch {
            id: toggle
            objectName: "topBarBluetoothSwitch"
            PunchiPointerCursor {}
            Accessible.name: qsTr("Bluetooth")
            enabled: root.control !== null && root.control.actionEnabled
            onCheckedChanged: if (root.control && checked !== root.control.powered) root.control.setPowered(checked)
            readonly property Connections stateChanges: Connections {
                target: root.control
                function onPoweredChanged() { if (!toggle.pressed) toggle.checked = root.control.powered }
                function onPendingChanged() { if (!root.control.pending) toggle.checked = root.control.powered }
                function onErrorCodeChanged() { toggle.checked = root.control.powered }
            }
        }
    }
}
