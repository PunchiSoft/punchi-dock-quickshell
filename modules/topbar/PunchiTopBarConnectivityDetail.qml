// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

FocusScope {
    id: root
    objectName: "topBarConnectivityDetail"
    property bool pointerEmphasis: true
    // The expanding surface is a sibling that grows over the card. Keep the
    // detail content above it; equal z let the surface paint over the rows.
    z: 1
    required property bool bluetooth
    property var control: null
    signal backRequested()
    signal settingsRequested()
    function focusFirst(): void { backButton.forceActiveFocus(Qt.PopupFocusReason) }
    Keys.onEscapePressed: root.backRequested()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            Layout.fillWidth: true
            ToolButton {
                id: backButton
                objectName: "topBarConnectivityBack"
                icon.name: "go-previous-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Back to quick controls")
                onClicked: root.backRequested()
            }
            Label {
                Layout.fillWidth: true
                text: root.bluetooth ? qsTr("Bluetooth") : qsTr("Wi-Fi")
                font.bold: true
                elide: Text.ElideRight
            }
            ToolButton {
                id: scanButton
                objectName: "topBarWifiScanButton"
                visible: !root.bluetooth && root.control !== null
                    && root.control.scannerSupported === true
                enabled: root.control !== null && root.control.available === true
                    && root.control.enabled === true
                icon.name: "view-refresh-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Scan for networks")
                onClicked: if (root.control) root.control.refreshScan()
            }
            ToolButton {
                icon.name: "settings-configure"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: root.bluetooth ? qsTr("Bluetooth settings") : qsTr("Network settings")
                onClicked: root.settingsRequested()
            }
        }
        Label {
            Layout.fillWidth: true
            text: root.control ? root.control.statusText : qsTr("Unavailable")
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
        Label {
            objectName: "topBarConnectivityEmpty"
            Layout.fillWidth: true
            visible: entries.count === 0 && root.control !== null && root.control.available
                && (root.bluetooth ? root.control.powered && !root.control.blocked : root.control.enabled)
            text: root.bluetooth ? qsTr("No Bluetooth devices")
                : (root.control && root.control.scanning === true) ? qsTr("Scanning…")
                : qsTr("No Wi-Fi networks")
            wrapMode: Text.WordWrap
        }
        ListView {
            id: entries
            objectName: "topBarConnectivityEntries"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.control ? (root.bluetooth ? root.control.devices || [] : root.control.networks || []) : []
            Accessible.name: root.bluetooth ? qsTr("Bluetooth devices") : qsTr("Wi-Fi networks")
            ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                id: entry
                required property var modelData
                readonly property bool secure: !root.bluetooth && root.control
                    ? root.control.isSecure(entry.modelData) : false
                readonly property string security: !root.bluetooth && root.control
                    ? root.control.securityName(entry.modelData) : ""
                readonly property string networkState: !root.bluetooth && root.control
                    ? root.control.networkStatus(entry.modelData) : ""
                readonly property string displayName: String(entry.modelData.name
                    || (root.bluetooth ? entry.modelData.address : "") || "")
                width: entries.width
                height: Math.max(row.implicitHeight + Kirigami.Units.smallSpacing * 2,
                    Kirigami.Units.gridUnit * 1.5)
                Accessible.role: Accessible.ListItem
                Accessible.name: [entry.displayName, entry.security, entry.networkState]
                    .filter(part => part.length > 0).join(", ")
                HoverHandler {
                    id: rowHover
                }
                PunchiPopupRowHighlight {
                    objectName: "topBarNetworkRowHighlight"
                    anchors.fill: parent
                    hovered: rowHover.hovered && root.pointerEmphasis
                }
                RowLayout {
                    id: row
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        objectName: "topBarNetworkSignal"
                        visible: !root.bluetooth
                        source: !root.bluetooth && root.control ? root.control.signalIcon(entry.modelData) : ""
                        color: Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }
                    Kirigami.Icon {
                        objectName: "topBarNetworkSecurity"
                        visible: entry.secure
                        source: "object-locked"
                        color: Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }
                    Label {
                        objectName: "topBarNetworkName"
                        Layout.fillWidth: true
                        text: entry.displayName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                    Label {
                        objectName: "topBarNetworkState"
                        visible: text.length > 0
                        text: root.bluetooth
                            ? (entry.modelData.connected ? qsTr("Connected")
                                : entry.modelData.paired ? qsTr("Paired") : "")
                            : entry.networkState
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
        }
    }
}
