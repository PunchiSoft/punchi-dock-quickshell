// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

ColumnLayout {
    id: root
    property var audioObject: null
    property var control: null
    property string label: ""
    property string iconName: "audio-volume-high"
    property int kind: 0
    readonly property bool device: kind < 2
    readonly property bool muted: !!(audioObject && audioObject.muted)
    readonly property int percent: control ? control.percentageFor(audioObject) : 0
    onAudioObjectChanged: if (volume && volume.pressed) volume.gestureStale = true
    spacing: Kirigami.Units.smallSpacing / 2
    RowLayout {
        Layout.fillWidth: true
        RadioButton {
            objectName: "audioDefaultButton"
            PunchiPointerCursor {}
            visible: root.device
            checked: !!(root.audioObject && root.audioObject["default"])
            Accessible.name: qsTr("Use %1 as default").arg(root.label)
            onClicked: {
                if (root.control) root.control.setDefault(root.audioObject)
                checked = Qt.binding(() => !!(root.audioObject && root.audioObject["default"]))
            }
        }
        Kirigami.Icon {
            source: root.iconName
            visible: !root.device
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
            Accessible.ignored: true
        }
        Label {
            text: root.label
            textFormat: Text.PlainText
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        ToolButton {
            objectName: "audioMicTestButton"
            PunchiPointerCursor {}
            readonly property bool activeTarget: !!(root.control && root.control.micTestTarget === root.audioObject)
            visible: root.kind === 1 && !!(root.control && root.control.micTestAvailable)
            checkable: true
            checked: activeTarget
            icon.name: activeTarget && root.control && root.control.micTestRecording
                ? "media-playback-stop" : "audio-input-microphone-symbolic"
            Accessible.name: activeTarget && root.control && root.control.micTestRecording
                ? qsTr("Stop testing %1").arg(root.label)
                : qsTr("Test %1").arg(root.label)
            onClicked: {
                if (root.control) {
                    if (activeTarget && root.control.micTestRecording) root.control.stopMicTest()
                    else root.control.startMicTest(root.audioObject)
                }
                checked = Qt.binding(() => activeTarget)
            }
        }
        ToolButton {
            objectName: "audioOptionsButton"
            PunchiPointerCursor {}
            icon.name: "overflow-menu"
            Accessible.name: qsTr("Options for %1").arg(root.label)
            onClicked: if (root.control) root.control.openOptions(root.audioObject,root.kind,this)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        ToolButton {
            objectName: "audioMuteButton"
            PunchiPointerCursor {}
            icon.name: root.kind === 1 || root.kind === 3
                ? (root.muted ? "microphone-sensitivity-muted" : "microphone-sensitivity-high")
                : (root.muted ? "audio-volume-muted" : root.iconName)
            Accessible.name: root.muted ? qsTr("Unmute %1").arg(root.label) : qsTr("Mute %1").arg(root.label)
            onClicked: if (root.control) root.control.toggleMuted(root.audioObject)
        }
        Slider {
            id: volume
            objectName: "audioObjectVolumeSlider"
            PunchiPointerCursor {}
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            enabled: root.audioObject !== null && root.control !== null
            from: 0
            to: root.control ? Math.max(root.control.maximumPercent,root.percent) : 100
            value: root.percent
            stepSize: 1
            Kirigami.StyleHints.tickMarkStepSize: -1
            Accessible.name: qsTr("Volume of %1").arg(root.label)
            property var gestureTarget: null
            property bool gestureStale: false
            onPressedChanged: {
                if (pressed) {
                    gestureTarget = root.audioObject
                    gestureStale = false
                } else {
                    value = Qt.binding(() => root.percent)
                    // Preserve rejection through a late moved signal on release.
                    Qt.callLater(function() { volume.gestureTarget = null; volume.gestureStale = false })
                }
            }
            onMoved: {
                const accepted = !gestureStale && root.control
                    && (!pressed || gestureTarget === root.audioObject)
                    && root.control.setPercent(root.audioObject,value)
                if (!accepted) value = Qt.binding(() => root.percent)
            }
        }
        Label {
            objectName: "audioPercentLabel"
            text: qsTr("%1%").arg(root.percent)
            color: root.percent > 100 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
            horizontalAlignment: Text.AlignRight
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
            Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 2.5)
        }
    }
}
