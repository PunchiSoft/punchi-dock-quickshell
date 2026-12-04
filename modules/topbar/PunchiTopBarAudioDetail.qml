// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: root
    property var control: null
    property bool active: false
    readonly property var preferences: control ? control.preferences : null
    signal backRequested()
    signal settingsRequested()
    objectName: "topBarAudioDetail"
    implicitHeight: Kirigami.Units.gridUnit * 24
    function focusFirst(): void { back.forceActiveFocus(Qt.PopupFocusReason) }
    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            Layout.fillWidth: true
            ToolButton {
                id: back
                objectName: "audioDetailBack"
                icon.name: "go-previous"
                Accessible.name: qsTr("Back")
                onClicked: root.backRequested()
            }
            Label { text: qsTr("Sound volume"); Layout.fillWidth: true; elide: Text.ElideRight }
            ToolButton {
                objectName: "audioOsdToggle"
                enabled: !!(root.preferences && root.preferences.osdWritable)
                icon.name: root.preferences && root.preferences.osdVisible ? "view-visible" : "view-hidden"
                Accessible.name: root.preferences && root.preferences.osdVisible
                    ? qsTr("Hide Plasma volume indicator") : qsTr("Show Plasma volume indicator")
                onClicked: if (root.preferences) root.preferences.setOsdVisible(!root.preferences.osdVisible)
            }
            ToolButton {
                objectName: "audioDetailSettings"
                icon.name: "settings-configure"
                Accessible.name: qsTr("Sound settings")
                onClicked: root.settingsRequested()
            }
        }
        TabBar {
            id: tabs
            objectName: "audioDetailTabs"
            implicitWidth: 0
            Layout.fillWidth: true
            TabButton { width: tabs.availableWidth/2; objectName: "audioDevicesTab"; text: qsTr("Devices") }
            TabButton { width: tabs.availableWidth/2; objectName: "audioApplicationsTab"; text: qsTr("Applications") }
        }
        Item {
            id: contentArea
            objectName: "audioDetailContent"
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property bool available: !!(root.control && root.control.available)
            readonly property bool empty: contentArea.available && outputList.count === 0 && inputList.count === 0
            Kirigami.PlaceholderMessage {
                objectName: "audioUnavailableStatus"
                anchors.centerIn: parent
                width: Math.max(0, parent.width - Kirigami.Units.largeSpacing * 4)
                visible: !contentArea.available
                icon.name: "audio-volume-muted"
                text: qsTr("Unavailable")
            }
            Kirigami.PlaceholderMessage {
                objectName: "audioEmptyStatus"
                anchors.centerIn: parent
                width: Math.max(0, parent.width - Kirigami.Units.largeSpacing * 4)
                visible: contentArea.empty
                icon.name: "edit-none"
                text: tabs.currentIndex === 0
                    ? qsTr("No output or input devices found")
                    : qsTr("No applications playing or recording audio")
            }
            ColumnLayout {
                anchors.fill: parent
                spacing: Kirigami.Units.smallSpacing
                visible: contentArea.available && !contentArea.empty
                Label {
                    visible: outputList.count > 0
                    text: tabs.currentIndex === 0 ? qsTr("Output devices") : qsTr("Playback applications")
                    font.bold: true
                }
                PunchiTopBarAudioList {
                    id: outputList
                    visible: count > 0
                    Layout.preferredHeight: Math.max(1,Math.min(count,3))*Kirigami.Units.gridUnit*4.5
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 2
                    control: root.control
                    kind: tabs.currentIndex === 0 ? 0 : 2
                    model: root.active && root.control ? (kind === 0 ? root.control.outputs : root.control.playback) : null
                    Accessible.name: kind === 0 ? qsTr("Output devices") : qsTr("Playback applications")
                }
                Label {
                    visible: inputList.count > 0
                    text: tabs.currentIndex === 0 ? qsTr("Input devices") : qsTr("Recording applications")
                    font.bold: true
                }
                PunchiTopBarAudioList {
                    id: inputList
                    visible: count > 0
                    Layout.preferredHeight: Math.max(1,Math.min(count,3))*Kirigami.Units.gridUnit*4.5
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 2
                    control: root.control
                    kind: tabs.currentIndex === 0 ? 1 : 3
                    model: root.active && root.control ? (kind === 1 ? root.control.inputs : root.control.recording) : null
                    Accessible.name: kind === 1 ? qsTr("Input devices") : qsTr("Recording applications")
                }
            }
        }
        Switch {
            objectName: "audioRaiseMaximumVolume"
            text: qsTr("Raise maximum volume")
            checked: !!(root.preferences && root.preferences.boostEnabled)
            enabled: !!(root.preferences && root.preferences.boostWritable)
            onToggled: {
                const requested = checked
                checked = Qt.binding(() => !!(root.preferences && root.preferences.boostEnabled))
                if (root.preferences) root.preferences.setBoostEnabled(requested)
            }
        }
    }
}
