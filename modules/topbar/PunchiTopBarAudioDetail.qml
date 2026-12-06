// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

Item {
    id: root
    property var control: null
    property bool active: false
    readonly property var preferences: control ? control.preferences : null
    signal backRequested()
    signal settingsRequested()
    objectName: "topBarAudioDetail"
    implicitHeight: Kirigami.Units.gridUnit * 30
    function clearMicTestState(): void {
        if (root.control && typeof root.control.clearMicTest === "function") root.control.clearMicTest()
    }
    function focusFirst(): void { back.forceActiveFocus(Qt.PopupFocusReason) }
    onActiveChanged: if (!root.active) root.clearMicTestState()
    Component.onDestruction: root.clearMicTestState()
    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            Layout.fillWidth: true
            ToolButton {
                id: back
                objectName: "audioDetailBack"
                PunchiPointerCursor {}
                icon.name: "go-previous"
                Accessible.name: qsTr("Back")
                onClicked: root.backRequested()
            }
            Label { text: qsTr("Sound volume"); Layout.fillWidth: true; elide: Text.ElideRight }
            ToolButton {
                objectName: "audioOsdToggle"
                PunchiPointerCursor {}
                enabled: !!(root.preferences && root.preferences.osdWritable)
                icon.name: root.preferences && root.preferences.osdVisible ? "view-visible" : "view-hidden"
                Accessible.name: root.preferences && root.preferences.osdVisible
                    ? qsTr("Hide Plasma volume indicator") : qsTr("Show Plasma volume indicator")
                onClicked: if (root.preferences) root.preferences.setOsdVisible(!root.preferences.osdVisible)
            }
            ToolButton {
                objectName: "audioDetailSettings"
                PunchiPointerCursor {}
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
            onCurrentIndexChanged: if (currentIndex !== 0) root.clearMicTestState()
            TabButton {
                width: tabs.availableWidth/2
                objectName: "audioDevicesTab"
                text: qsTr("Devices")
                PunchiPointerCursor {}
            }
            TabButton {
                width: tabs.availableWidth/2
                objectName: "audioApplicationsTab"
                text: qsTr("Applications")
                PunchiPointerCursor {}
            }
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
                    Layout.preferredHeight: count > 0
                        ? Math.min(Math.max(contentHeight, Kirigami.Units.gridUnit * 4),
                            Kirigami.Units.gridUnit * 14) : 0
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
                    Layout.preferredHeight: count > 0
                        ? Math.min(Math.max(contentHeight, Kirigami.Units.gridUnit * 4),
                            Kirigami.Units.gridUnit * 14) : 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 2
                    control: root.control
                    kind: tabs.currentIndex === 0 ? 1 : 3
                    model: root.active && root.control ? (kind === 1 ? root.control.inputs : root.control.recording) : null
                    Accessible.name: kind === 1 ? qsTr("Input devices") : qsTr("Recording applications")
                }
                ColumnLayout {
                    id: micTestPanel
                    objectName: "audioMicTestPanel"
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    visible: tabs.currentIndex === 0 && inputList.count > 0 && !!(root.control
                        && root.control.micTestAvailable
                        && (root.control.micTestTarget || root.control.micTestRecording
                            || root.control.micTestPlaying || root.control.micTestHasRecording
                            || (root.control.micTestError && root.control.micTestError !== "")))
                    Kirigami.Separator { Layout.fillWidth: true }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon {
                            source: "audio-input-microphone-symbolic"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Layout.preferredWidth
                            Accessible.ignored: true
                        }
                        Label {
                            text: qsTr("Microphone test")
                            font.bold: true
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            elide: Text.ElideRight
                        }
                        ToolButton {
                            objectName: "audioMicTestRecordButton"
                            PunchiPointerCursor {}
                            icon.name: root.control && root.control.micTestRecording
                                ? "media-playback-stop" : "media-record"
                            text: root.control && root.control.micTestRecording ? qsTr("Stop") : qsTr("Record")
                            display: ToolButton.TextBesideIcon
                            enabled: !!(root.control && (root.control.micTestRecording || root.control.micTestTarget))
                            Accessible.name: root.control && root.control.micTestRecording
                                ? qsTr("Stop microphone recording") : qsTr("Record microphone sample")
                            onClicked: {
                                if (!root.control) return
                                if (root.control.micTestRecording) root.control.stopMicTest()
                                else if (root.control.micTestTarget) root.control.startMicTest(root.control.micTestTarget)
                            }
                        }
                        ToolButton {
                            objectName: "audioMicTestPlayButton"
                            PunchiPointerCursor {}
                            icon.name: root.control && root.control.micTestPlaying
                                ? "media-playback-stop" : "media-playback-start"
                            text: root.control && root.control.micTestPlaying ? qsTr("Stop") : qsTr("Play")
                            display: ToolButton.TextBesideIcon
                            enabled: !!(root.control && !root.control.micTestRecording
                                && (root.control.micTestPlaying || root.control.micTestHasRecording))
                            Accessible.name: root.control && root.control.micTestPlaying
                                ? qsTr("Stop sample playback") : qsTr("Play recorded sample")
                            onClicked: {
                                if (!root.control) return
                                if (root.control.micTestPlaying) root.control.stopMicTestPlayback()
                                else root.control.playMicTest()
                            }
                        }
                        ToolButton {
                            objectName: "audioMicTestClearButton"
                            PunchiPointerCursor {}
                            icon.name: "edit-clear"
                            Accessible.name: qsTr("Close microphone test")
                            onClicked: {
                                const hadKeyboardFocus = visualFocus
                                root.clearMicTestState()
                                if (hadKeyboardFocus) Qt.callLater(() => back.forceActiveFocus(Qt.TabFocusReason))
                            }
                        }
                    }
                    ProgressBar {
                        objectName: "audioMicTestLevel"
                        Layout.fillWidth: true
                        from: 0
                        to: 1
                        value: root.control ? root.control.micTestLevel : 0
                        Accessible.name: qsTr("Microphone input level")
                    }
                    Label {
                        objectName: "audioMicTestErrorLabel"
                        visible: !!(root.control && root.control.micTestError && root.control.micTestError !== "")
                        text: root.control ? root.control.micTestError : ""
                        textFormat: Text.PlainText
                        color: Kirigami.Theme.negativeTextColor
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                }
            }
        }
        Switch {
            objectName: "audioRaiseMaximumVolume"
            PunchiPointerCursor {}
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
