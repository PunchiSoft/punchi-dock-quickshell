// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

Pane {
    id: root
    property var control: null
    property bool forceVisible: false
    property bool reducedMotion: false
    property var observedControl: null
    readonly property var currentPlayer: root.control ? root.control.player : null
    readonly property var currentTrack: root.control ? root.control.trackKey : null
    onCurrentPlayerChanged: if (progress && progress.pressed) progress.gestureStale = true
    onCurrentTrackChanged: if (progress && progress.pressed) progress.gestureStale = true
    objectName: "topBarMediaControl"
    visible: root.forceVisible || !!(root.control && root.control.available)
    padding: Kirigami.Units.smallSpacing
    implicitWidth: Kirigami.Units.gridUnit * 20
    function focusFirst(): void { playPause.forceActiveFocus(Qt.PopupFocusReason) }
    function timeText(seconds: real): string {
        const value = Math.max(0,Math.floor(seconds))
        return Math.floor(value/60) + ":" + String(value%60).padStart(2,"0")
    }
    function synchronizeObservation(): void {
        if (root.observedControl && typeof root.observedControl.observePosition === "function")
            root.observedControl.observePosition(root,false)
        root.observedControl = root.control
        if (root.control && typeof root.control.observePosition === "function")
            root.control.observePosition(root,root.visible)
    }
    function synchronizePrimary(): void {
        if (!primarySurface || !playMorph) return
        if (root.reducedMotion || !root.visible) {
            playMorph.stop()
            primarySurface.radius = primarySurface.targetRadius
        } else {
            playMorph.to = primarySurface.targetRadius
            if (!playMorph.running) playMorph.start()
        }
    }
    onReducedMotionChanged: synchronizePrimary()
    onVisibleChanged: { synchronizeObservation(); synchronizePrimary() }
    onControlChanged: synchronizeObservation()
    Component.onCompleted: { synchronizeObservation(); synchronizePrimary() }
    Component.onDestruction: if (root.observedControl && typeof root.observedControl.observePosition === "function")
        root.observedControl.observePosition(root,false)
    SpringAnimation {
        id: playMorph
        target: primarySurface
        property: "radius"
        spring: 3.9
        damping: 0.34
        epsilon: 0.1
    }
    background: Rectangle {
        radius: Kirigami.Units.cornerRadius * 2
        color: Qt.alpha(Kirigami.Theme.backgroundColor,0.8)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor,0.12)
    }
    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.mediumSpacing
            Item {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                Layout.preferredHeight: width
                Image {
                    id: cover
                    objectName: "topBarMediaArtwork"
                    anchors.fill: parent
                    source: root.visible && root.control ? root.control.artwork : ""
                    sourceSize: Qt.size(Kirigami.Units.gridUnit*4,Kirigami.Units.gridUnit*4)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                    Accessible.ignored: true
                }
                Kirigami.Icon {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    source: "audio-x-generic"
                    visible: cover.status !== Image.Ready
                    Accessible.ignored: true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Kirigami.Units.smallSpacing
                Label {
                    text: root.control ? root.control.playerName : ""
                    textFormat: Text.PlainText
                    visible: text.length > 0
                    color: Kirigami.Theme.disabledTextColor
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Label {
                    text: root.control && root.control.available ? root.control.title : qsTr("Media")
                    textFormat: Text.PlainText
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Label {
                    text: root.control && root.control.available ? root.control.statusText : qsTr("No media player")
                    textFormat: Text.PlainText
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
        RowLayout {
            visible: !!(root.control && root.control.positionSupported && root.control.length > 0)
            Layout.fillWidth: true
            Label { text: root.timeText(progress.pressed ? progress.value : (root.control ? root.control.position : 0)); font: Kirigami.Theme.smallFont }
            Slider {
                id: progress
                objectName: "topBarMediaProgress"
                PunchiPointerCursor {}
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                from: 0
                stepSize: 1
                to: root.control ? Math.max(1,root.control.length) : 1
                enabled: !!(root.control && root.control.canSeek)
                Kirigami.StyleHints.tickMarkStepSize: -1
                Accessible.name: qsTr("Track position")
                background: PunchiTopBarMediaProgressTrack {
                    objectName: "topBarMediaProgressTrack"
                    x: progress.leftPadding + (progress.handle ? progress.handle.width / 2 : 0)
                    y: progress.topPadding + (progress.availableHeight - height) / 2
                    width: Math.max(0, progress.availableWidth - (progress.handle ? progress.handle.width : 0))
                    height: implicitHeight
                    position: progress.position
                    mirrored: progress.mirrored
                    playing: !!(root.control && root.control.playing)
                    reducedMotion: root.reducedMotion
                    activeColor: progress.enabled ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
                property var gesturePlayer: null
                property var gestureTrack: null
                property real gesturePosition: 0
                property bool inputGesture: false
                property bool gestureStale: false
                property int gestureGeneration: 0
                Binding { target: progress; property: "value"; value: root.control ? root.control.position : 0; when: !progress.pressed; restoreMode: Binding.RestoreNone }
                onPressedChanged: {
                    if (pressed && root.control) {
                        gestureGeneration++
                        gesturePlayer = root.control.player
                        gestureTrack = root.control.trackKey
                        gesturePosition = value
                        inputGesture = true
                        gestureStale = false
                    } else if (root.control && gesturePlayer) {
                        if (!gestureStale) root.control.seekTo(gesturePlayer,gestureTrack,gesturePosition)
                        const generation = gestureGeneration
                        Qt.callLater(function() {
                            if (progress && progress.gestureGeneration === generation) {
                                progress.gesturePlayer=null;progress.inputGesture=false;progress.gestureStale=false
                            }
                        })
                    }
                }
                onMoved: {
                    if (pressed) gesturePosition = value
                    else if (!inputGesture && root.control)
                        root.control.seekTo(root.control.player,root.control.trackKey,value)
                }
            }
            Label { text: root.timeText(root.control ? root.control.length : 0); font: Kirigami.Theme.smallFont }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.largeSpacing
            ToolButton {
                objectName: "topBarMediaPrevious"
                PunchiPointerCursor {}
                icon.name: "media-skip-backward"
                Accessible.name: qsTr("Previous track")
                enabled: !!(root.control && root.control.canPrevious)
                onClicked: if (root.control) root.control.dispatch("previous")
            }
            ToolButton {
                id: playPause
                objectName: "topBarMediaPlayPause"
                PunchiPointerCursor {}
                Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.5
                icon.name: root.control && root.control.playing ? "media-playback-pause" : "media-playback-start"
                icon.color: Kirigami.Theme.highlightedTextColor
                Accessible.name: root.control && root.control.playing ? qsTr("Pause") : qsTr("Play")
                enabled: !!(root.control && root.control.canPlayPause)
                onClicked: if (root.control) root.control.dispatch("play-pause")
                contentItem: Kirigami.Icon {
                    objectName: "topBarMediaPrimaryIcon"
                    source: playPause.icon.name
                    color: playPause.enabled ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: implicitWidth
                    Accessible.ignored: true
                }
                background: Rectangle {
                    id: primarySurface
                    objectName: "topBarMediaPrimarySurface"
                    readonly property real targetRadius: root.control && root.control.playing
                        ? Kirigami.Units.cornerRadius*2 : height/2
                    color: playPause.enabled ? Kirigami.Theme.highlightColor : Kirigami.Theme.alternateBackgroundColor
                    radius: Kirigami.Units.cornerRadius*2
                    onTargetRadiusChanged: root.synchronizePrimary()
                    border.width: playPause.activeFocus ? 1 : 0
                    border.color: Kirigami.Theme.highlightedTextColor
                }
            }
            ToolButton {
                objectName: "topBarMediaNext"
                PunchiPointerCursor {}
                icon.name: "media-skip-forward"
                Accessible.name: qsTr("Next track")
                enabled: !!(root.control && root.control.canNext)
                onClicked: if (root.control) root.control.dispatch("next")
            }
        }
    }
}
