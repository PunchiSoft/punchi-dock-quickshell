// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// KDE Connect device balloon: lists paired devices with reachability, battery
// state, native Ping / Find My Phone / SFTP browse actions, and direct access
// to the KDE Connect application.
ColumnLayout {
    id: root
    property var control: null
    property bool appAvailable: true
    property bool reducedMotion: false
    objectName: "topBarKdeConnectControl"
    spacing: Kirigami.Units.smallSpacing
    signal openAppRequested()
    signal actionDispatched()

    readonly property var devices: root.control && Array.isArray(root.control.devices)
        ? root.control.devices : []

    function focusFirst(): void {
        if (openAppButton.enabled) openAppButton.forceActiveFocus(Qt.PopupFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "kdeconnect-symbolic"
            fallback: "kdeconnect"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            isMask: true
            color: Kirigami.Theme.textColor
            Accessible.ignored: true
        }

        Label {
            Layout.fillWidth: true
            text: qsTr("KDE Connect")
            font.weight: Font.DemiBold
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        ToolButton {
            id: openAppButton
            objectName: "topBarKdeConnectOpenApp"
            PunchiPointerCursor {}
            enabled: root.appAvailable
            icon.name: "settings-configure"
            Accessible.name: qsTr("Open KDE Connect")
            ToolTip.visible: hovered
            ToolTip.text: qsTr("Open KDE Connect…")
            onClicked: root.openAppRequested()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    Label {
        objectName: "topBarKdeConnectEmpty"
        visible: !(root.control && root.control.available && root.devices.length > 0)
        Layout.fillWidth: true
        text: root.control && root.control.available
            ? qsTr("No paired devices found. Open KDE Connect to pair a phone or tablet.")
            : qsTr("KDE Connect daemon is not running.")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: !!(root.control && root.control.available && root.devices.length > 0)

        Repeater {
            id: deviceRepeater
            model: root.devices
            delegate: PunchiKdeConnectDeviceRow {}
        }
    }

    component PunchiKdeConnectDeviceRow: Rectangle {
        id: deviceCard
        required property var modelData
        required property int index
        readonly property string deviceId: modelData && modelData.id ? String(modelData.id) : ""
        readonly property string deviceName: modelData && modelData.name ? String(modelData.name) : deviceId
        readonly property string iconSource: modelData && modelData.iconName ? String(modelData.iconName) : "smartphone"
        readonly property bool reachable: !!(modelData && modelData.reachable)
        readonly property int batteryCharge: modelData && modelData.batteryCharge !== undefined
            ? Number(modelData.batteryCharge) : -1
        readonly property bool batteryCharging: !!(modelData && modelData.batteryCharging)
        readonly property bool canPing: !!(modelData && modelData.canPing)
        readonly property bool canRing: !!(modelData && modelData.canRing)
        readonly property bool canBrowse: !!(modelData && modelData.canBrowse)
        readonly property string subtitleText: {
            if (!reachable) return qsTr("Disconnected")
            if (batteryCharge >= 0)
                return batteryCharging
                    ? qsTr("Connected · %1% (Charging)").arg(batteryCharge)
                    : qsTr("Connected · %1%").arg(batteryCharge)
            return qsTr("Connected")
        }

        objectName: "topBarKdeConnectDevice-" + deviceCard.deviceId
        Layout.fillWidth: true
        implicitHeight: rowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius * 1.5
        color: deviceCard.reachable
            ? Qt.alpha(Kirigami.Theme.textColor, 0.06)
            : Qt.alpha(Kirigami.Theme.textColor, 0.03)
        border.width: 1
        border.color: deviceCard.reachable
            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
            : Qt.alpha(Kirigami.Theme.textColor, 0.10)

        RowLayout {
            id: rowLayout
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: deviceCard.iconSource
                fallback: "smartphone"
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                opacity: deviceCard.reachable ? 1.0 : 0.55
                Accessible.ignored: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    text: deviceCard.deviceName
                    font.weight: Font.DemiBold
                    color: deviceCard.reachable ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Label {
                    objectName: "topBarKdeConnectSubtitle-" + deviceCard.deviceId
                    Layout.fillWidth: true
                    text: deviceCard.subtitleText
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            ToolButton {
                objectName: "topBarKdeConnectBrowse-" + deviceCard.deviceId
                visible: deviceCard.canBrowse
                PunchiPointerCursor {}
                icon.name: "folder-open-symbolic"
                display: AbstractButton.IconOnly
                Accessible.name: qsTr("Browse files on %1").arg(deviceCard.deviceName)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Browse files")
                onClicked: {
                    if (root.control) root.control.browseDevice(deviceCard.deviceId)
                    root.actionDispatched()
                }
            }

            ToolButton {
                objectName: "topBarKdeConnectPing-" + deviceCard.deviceId
                visible: deviceCard.canPing
                PunchiPointerCursor {}
                icon.name: "dialog-information-symbolic"
                display: AbstractButton.IconOnly
                Accessible.name: qsTr("Ping %1").arg(deviceCard.deviceName)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Send ping")
                onClicked: {
                    if (root.control) root.control.pingDevice(deviceCard.deviceId)
                    root.actionDispatched()
                }
            }

            ToolButton {
                objectName: "topBarKdeConnectRing-" + deviceCard.deviceId
                visible: deviceCard.canRing
                PunchiPointerCursor {}
                icon.name: "irc-voice"
                display: AbstractButton.IconOnly
                Accessible.name: qsTr("Ring %1").arg(deviceCard.deviceName)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Find device (ring)")
                onClicked: {
                    if (root.control) root.control.ringDevice(deviceCard.deviceId)
                    root.actionDispatched()
                }
            }
        }
    }
}
