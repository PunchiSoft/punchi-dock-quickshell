// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

FocusScope {
    id: root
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
                icon.name: "settings-configure"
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
            Layout.fillWidth: true
            visible: entries.count === 0 && root.control !== null && root.control.available
                && (root.bluetooth ? root.control.powered && !root.control.blocked : root.control.enabled)
            text: root.bluetooth ? qsTr("No Bluetooth devices") : qsTr("No Wi-Fi networks")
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
            delegate: RowLayout {
                id: entry
                required property var modelData
                width: entries.width
                height: Math.max(implicitHeight, Kirigami.Units.gridUnit * 1.5)
                spacing: Kirigami.Units.smallSpacing
                Label {
                    Layout.fillWidth: true
                    text: String(entry.modelData.name || (root.bluetooth ? entry.modelData.address : "") || "")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                Label {
                    visible: text.length > 0
                    text: entry.modelData.connected ? qsTr("Connected")
                        : root.bluetooth && entry.modelData.paired ? qsTr("Paired") : ""
                    font: Kirigami.Theme.smallFont
                }
            }
        }
    }
}
