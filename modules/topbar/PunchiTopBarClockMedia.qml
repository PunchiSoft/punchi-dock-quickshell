// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Extended Media tab inside the Clock Balloon. Reuses PunchiMediaControlService
// (including position observation and guarded seeking over PunchiTopBarMediaProgressTrack)
// and displays real gated PipeWire audio spectrum levels when active without
// fabricating any wave motion when paused or unavailable.
ColumnLayout {
    id: root
    property var control: null
    property var spectrum: null
    property var equalizer: null
    property var audio: null
    property var outputsService: null
    property bool showOutputSelector: true
    signal audioSettingsRequested()
    property bool multicolorSpectrum: true
    property string artworkStyle: "rounded"
    property string mediaLayout: "classic"
    property bool reducedMotion: false

    property var observedControl: null
    readonly property var currentPlayer: root.control ? root.control.player : null
    readonly property var currentTrack: root.control ? root.control.trackKey : null
    readonly property bool hasPlayer: !!(root.control && root.control.available)
    readonly property bool hasPosition: !!(root.control && root.control.positionSupported
        && root.control.length > 0)
    readonly property bool sideArtworkActive: root.mediaLayout === "sideArtwork"
        && (root.width <= 0 || root.width >= 420)
    readonly property bool spectrumActive: !!(root.control && root.control.playing
        && root.spectrum && root.spectrum.available
        && root.spectrum.levels && root.spectrum.levels.length > 0)

    readonly property bool expandable: equalizerLoader.active && !!root.equalizer?.available
    objectName: "clockMediaTab"
    spacing: Kirigami.Units.smallSpacing * 1.5

    onCurrentPlayerChanged: if (progress && progress.pressed) progress.gestureStale = true
    onCurrentTrackChanged: if (progress && progress.pressed) progress.gestureStale = true

    function lerpChannel(a: real, b: real, t: real): real {
        return a + (b - a) * t
    }
    function bandColor(bandIndex: int, bandCount: int): color {
        if (!root.spectrum || !root.spectrum.active)
            return Qt.alpha(Kirigami.Theme.textColor, 0.25)
        if (!root.multicolorSpectrum)
            return Kirigami.Theme.highlightColor
        const norm = bandCount > 1 ? Math.max(0, Math.min(1, bandIndex / (bandCount - 1))) : 0
        const scaled = norm * 3.0
        const idx = Math.min(2, Math.floor(scaled))
        const frac = scaled - idx
        const c1 = idx === 0
            ? Kirigami.Theme.highlightColor
            : (idx === 1 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.neutralTextColor)
        const c2 = idx === 0
            ? Kirigami.Theme.positiveTextColor
            : (idx === 1 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.negativeTextColor)
        return Qt.rgba(
            lerpChannel(c1.r, c2.r, frac),
            lerpChannel(c1.g, c2.g, frac),
            lerpChannel(c1.b, c2.b, frac),
            1.0)
    }
    function timeText(seconds: real): string {
        const value = Math.max(0, Math.floor(seconds))
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0")
    }
    function synchronizeObservation(): void {
        if (root.observedControl && typeof root.observedControl.observePosition === "function")
            root.observedControl.observePosition(root, false)
        root.observedControl = root.control
        if (root.control && typeof root.control.observePosition === "function")
            root.control.observePosition(root, root.visible)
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
        root.observedControl.observePosition(root, false)

    SpringAnimation {
        id: playMorph
        target: primarySurface
        property: "radius"
        spring: 3.9
        damping: 0.34
        epsilon: 0.1
    }

    PunchiTopBarSection {
        Layout.fillWidth: true
        padding: Kirigami.Units.mediumSpacing
        spacing: Kirigami.Units.smallSpacing

        GridLayout {
            id: mediaCardGrid
            objectName: "clockMediaCardGrid"
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Kirigami.Units.mediumSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            PunchiTopBarMediaArtwork {
                id: artworkView
                artwork: root.control ? root.control.artwork : ""
                album: root.control && root.control.album ? root.control.album : ""
                artworkStyle: root.artworkStyle
                scaleFactor: root.sideArtworkActive ? 1.5 : 1.0
                playing: !!(root.control && root.control.playing)
                active: root.visible
                reducedMotion: root.reducedMotion
                Layout.row: 0
                Layout.column: 0
                Layout.rowSpan: root.sideArtworkActive ? 2 : 1
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                id: mediaMetadataColumn
                objectName: "clockMediaMetadataColumn"
                Layout.row: 0
                Layout.column: 1
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                spacing: 2

                RowLayout {
                    id: mediaChipRow
                    objectName: "clockMediaChipRow"
                    Layout.fillWidth: true
                    Layout.minimumHeight: Math.round(Kirigami.Units.gridUnit * 1.3)
                    Layout.preferredHeight: Math.max(
                        Math.round(Kirigami.Units.gridUnit * 1.3),
                        playerChip.implicitHeight,
                        openAppButton.implicitHeight)
                    spacing: Kirigami.Units.smallSpacing

                    AbstractButton {
                        id: playerChip
                        objectName: "clockMediaPlayerChip"
                        readonly property int count: root.control && root.control.playerCount !== undefined
                            ? Number(root.control.playerCount) : 0
                        readonly property int activeIdx: root.control && root.control.activePlayerIndex !== undefined
                            ? Number(root.control.activePlayerIndex) : 0
                        visible: !!(root.control && root.control.available && root.control.playerName)
                        enabled: count > 1
                        hoverEnabled: true
                        focusPolicy: count > 1 ? Qt.StrongFocus : Qt.NoFocus
                        leftPadding: Kirigami.Units.smallSpacing * 1.4
                        rightPadding: Kirigami.Units.smallSpacing * 1.4
                        topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.5))
                        bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.5))
                        implicitWidth: chipRow.implicitWidth + leftPadding + rightPadding
                        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.25,
                            chipRow.implicitHeight + topPadding + bottomPadding)
                        Accessible.name: root.control && root.control.playerName
                            ? root.control.playerName : qsTr("Media player")
                        Accessible.role: count > 1 ? Accessible.Button : Accessible.StaticText
                        PunchiBalloonTooltip {
                            objectName: "clockMediaPlayerTooltip"
                            targetItem: playerChip
                            text: qsTr("Switch media player")
                            visible: playerChip.hovered && playerChip.count > 1
                        }
                        onClicked: if (root.control && typeof root.control.cyclePlayer === "function")
                            root.control.cyclePlayer()

                        HoverHandler {
                            enabled: playerChip.enabled
                            cursorShape: Qt.PointingHandCursor
                        }

                        background: Rectangle {
                            radius: height / 2
                            color: playerChip.hovered && playerChip.enabled
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                                : Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            border.width: 1
                            border.color: playerChip.visualFocus
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                        }

                        contentItem: RowLayout {
                            id: chipRow
                            spacing: Kirigami.Units.smallSpacing

                            Kirigami.Icon {
                                source: root.control && root.control.playerIconName
                                    ? root.control.playerIconName : "multimedia-player"
                                fallback: "multimedia-player"
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                isMask: false
                                Accessible.ignored: true
                            }

                            Label {
                                objectName: "clockMediaPlayerName"
                                text: root.control && root.control.playerName ? root.control.playerName : ""
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                color: Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                Layout.maximumWidth: Kirigami.Units.gridUnit * 9
                                textFormat: Text.PlainText
                            }

                            Row {
                                visible: playerChip.count > 1
                                spacing: 3
                                Layout.alignment: Qt.AlignVCenter
                                Repeater {
                                    model: Math.min(5, playerChip.count)
                                    delegate: Rectangle {
                                        required property int index
                                        width: index === playerChip.activeIdx ? 8 : 4
                                        height: 4
                                        radius: 2
                                        color: index === playerChip.activeIdx
                                            ? Kirigami.Theme.highlightColor
                                            : Qt.alpha(Kirigami.Theme.textColor, 0.35)
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    ToolButton {
                        id: spectrumInfoBtn
                        objectName: "clockMediaSpectrumInfo"
                        PunchiPointerCursor {}
                        visible: root.spectrumActive
                        icon.name: "help-about-symbolic"
                        icon.width: Kirigami.Units.iconSizes.small
                        icon.height: Kirigami.Units.iconSizes.small
                        icon.color: Kirigami.Theme.disabledTextColor
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.name: qsTr("Audio visualizer information")
                        PunchiBalloonTooltip {
                            objectName: "clockMediaSpectrumInfoTooltip"
                            targetItem: spectrumInfoBtn
                            text: qsTr("Monitors playback output only while Media is open; does not use your microphone.")
                            visible: spectrumInfoBtn.hovered || spectrumInfoBtn.activeFocus
                        }
                    }

                    AbstractButton {
                        id: openAppButton
                        objectName: "clockMediaOpenApp"
                        visible: !!(root.control && root.control.canOpenApp)
                        PunchiPointerCursor {}
                        hoverEnabled: true
                        focusPolicy: Qt.StrongFocus
                        leftPadding: Kirigami.Units.smallSpacing * 1.2
                        rightPadding: Kirigami.Units.smallSpacing * 1.2
                        topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.4))
                        bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.4))
                        implicitWidth: openRow.implicitWidth + leftPadding + rightPadding
                        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.2,
                            openRow.implicitHeight + topPadding + bottomPadding)
                        Accessible.name: qsTr("Bring player window to front")
                        PunchiBalloonTooltip {
                            objectName: "clockMediaOpenAppTooltip"
                            targetItem: openAppButton
                            text: qsTr("Bring %1 to front").arg(root.control && root.control.playerName
                                ? root.control.playerName : qsTr("player"))
                            visible: openAppButton.hovered
                        }
                        onClicked: if (root.control && typeof root.control.raisePlayer === "function")
                            root.control.raisePlayer()

                        background: Rectangle {
                            radius: Kirigami.Units.cornerRadius
                            color: openAppButton.pressed
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                                : (openAppButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.10) : "transparent")
                            border.width: openAppButton.visualFocus ? 1 : 0
                            border.color: Kirigami.Theme.highlightColor
                        }

                        contentItem: RowLayout {
                            id: openRow
                            spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                            Label {
                                text: qsTr("Focus")
                                font: Kirigami.Theme.smallFont
                                color: openAppButton.hovered
                                    ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                                textFormat: Text.PlainText
                            }
                            Kirigami.Icon {
                                source: "window-focus"
                                fallback: "view-restore"
                                Layout.preferredWidth: Math.round(Kirigami.Units.iconSizes.small * 0.85)
                                Layout.preferredHeight: Layout.preferredWidth
                                color: openAppButton.hovered
                                    ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                                Accessible.ignored: true
                            }
                        }
                    }
                }

                Label {
                    id: mediaTitleLabel
                    objectName: "clockMediaTitle"
                    text: root.control && root.control.available && root.control.title
                        ? root.control.title : qsTr("No media player")
                    font.bold: true
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumHeight: Math.ceil(titleMetrics.lineSpacing) + 2
                    Layout.preferredHeight: Math.ceil(titleMetrics.lineSpacing) + 2
                    Layout.maximumHeight: Math.ceil(titleMetrics.lineSpacing) + 2
                    textFormat: Text.PlainText
                    FontMetrics {
                        id: titleMetrics
                        font: mediaTitleLabel.font
                    }
                    HoverHandler {
                        id: titleHover
                        blocking: false
                    }
                    PunchiBalloonTooltip {
                        objectName: "clockMediaTitleTooltip"
                        targetItem: mediaTitleLabel
                        preferredEdge: "top"
                        text: mediaTitleLabel.text
                        visible: mediaTitleLabel.truncated && titleHover.hovered
                    }
                }

                Label {
                    id: mediaArtistLabel
                    objectName: "clockMediaArtist"
                    text: root.control && root.control.available
                        ? (root.control.artist || root.control.statusText)
                        : qsTr("Start playback in any MPRIS player")
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumHeight: Math.ceil(artistMetrics.lineSpacing) + 1
                    Layout.preferredHeight: Math.ceil(artistMetrics.lineSpacing) + 1
                    textFormat: Text.PlainText
                    FontMetrics {
                        id: artistMetrics
                        font: mediaArtistLabel.font
                    }
                }

                Label {
                    id: mediaAlbumLabel
                    objectName: "clockMediaAlbum"
                    readonly property string albumText: root.control && root.control.album
                        ? String(root.control.album) : ""
                    readonly property bool hasAlbum: !!(root.control && root.control.available
                        && albumText.length > 0 && albumText !== root.control.artist
                        && albumText !== root.control.title)
                    text: hasAlbum ? albumText : ""
                    opacity: hasAlbum ? 1.0 : 0.0
                    Accessible.ignored: !hasAlbum
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                    color: Kirigami.Theme.disabledTextColor
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.minimumHeight: Math.ceil(albumMetrics.lineSpacing) + 1
                    Layout.preferredHeight: Math.ceil(albumMetrics.lineSpacing) + 1
                    textFormat: Text.PlainText
                    FontMetrics {
                        id: albumMetrics
                        font: mediaAlbumLabel.font
                    }
                }
            }

            ColumnLayout {
                id: mediaControlsColumn
                objectName: "clockMediaControlsColumn"
                Layout.row: 1
                Layout.column: root.sideArtworkActive ? 1 : 0
                Layout.columnSpan: root.sideArtworkActive ? 1 : 2
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Kirigami.Units.smallSpacing

        // Fixed-height visualizer slot so PunchiSound never jumps vertically
        // between idle, paused, and playing states. Never fabricates motion.
        Item {
            id: spectrumSlot
            objectName: "clockMediaSpectrumSlot"
            Layout.fillWidth: true
            Layout.minimumHeight: Math.round(Kirigami.Units.gridUnit * 1.55)
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.55)

            RowLayout {
                anchors.fill: parent
                spacing: Kirigami.Units.smallSpacing
                visible: root.spectrumActive

                RowLayout {
                    id: spectrumRow
                    objectName: "clockMediaSpectrumBars"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))

                    Repeater {
                        model: root.spectrumActive ? root.spectrum.levels : []
                        delegate: Item {
                            id: bandSlot
                            required property int index
                            required property real modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 2
                            Layout.fillHeight: true

                            Rectangle {
                                objectName: "clockMediaSpectrumBar-" + bandSlot.index
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(3, Math.round(parent.height * Math.max(0.08, Math.min(1.0, bandSlot.modelData))))
                                radius: Math.min(width / 2, 2)
                                color: root.bandColor(bandSlot.index,
                                    root.spectrum && root.spectrum.levels ? root.spectrum.levels.length : 1)
                            }
                        }
                    }
                }

            }

            RowLayout {
                id: idleSpectrumBaseline
                objectName: "clockMediaSpectrumIdleBaseline"
                anchors.fill: parent
                visible: !root.spectrumActive
                spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                Accessible.ignored: true

                Repeater {
                    model: 24
                    delegate: Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 2
                        Layout.fillHeight: true
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 3
                            radius: Math.min(width / 2, 1.5)
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                        }
                    }
                }
            }
        }

        RowLayout {
            objectName: "clockMediaProgressRow"
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            opacity: root.hasPosition ? 1.0 : 0.45

            Label {
                text: root.timeText(root.hasPosition
                    ? (progress.pressed ? progress.value : root.control.position) : 0)
                font: Kirigami.Theme.smallFont
                textFormat: Text.PlainText
            }

            Slider {
                id: progress
                objectName: "clockMediaProgress"
                PunchiPointerCursor {}
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                from: 0
                stepSize: 1
                to: root.hasPosition ? Math.max(1, root.control.length) : 1
                enabled: !!(root.hasPosition && root.control && root.control.canSeek)
                Kirigami.StyleHints.tickMarkStepSize: -1
                Accessible.name: qsTr("Track position")
                background: PunchiTopBarMediaProgressTrack {
                    x: progress.leftPadding + (progress.handle ? progress.handle.width / 2 : 0)
                    y: progress.topPadding + (progress.availableHeight - height) / 2
                    width: Math.max(0, progress.availableWidth - (progress.handle ? progress.handle.width : 0))
                    height: implicitHeight
                    position: progress.position
                    mirrored: progress.mirrored
                    handleClearance: 8
                    playing: !!(root.control && root.control.playing)
                    reducedMotion: root.reducedMotion
                    activeColor: progress.enabled ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
                handle: Rectangle {
                    objectName: "clockMediaProgressHandle"
                    x: progress.leftPadding + progress.visualPosition * (progress.availableWidth - width)
                    y: progress.topPadding + (progress.availableHeight - height) / 2
                    width: 4
                    height: 15
                    radius: 2
                    color: progress.enabled ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                    border.width: progress.visualFocus ? 1 : 0
                    border.color: Kirigami.Theme.textColor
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
                        if (!gestureStale) root.control.seekTo(gesturePlayer, gestureTrack, gesturePosition)
                        const generation = gestureGeneration
                        Qt.callLater(function() {
                            if (progress && progress.gestureGeneration === generation) {
                                progress.gesturePlayer = null
                                progress.inputGesture = false
                                progress.gestureStale = false
                            }
                        })
                    }
                }
                onMoved: {
                    if (pressed) gesturePosition = value
                    else if (!inputGesture && root.control)
                        root.control.seekTo(root.control.player, root.control.trackKey, value)
                }
            }

            Label {
                text: root.timeText(root.hasPosition ? root.control.length : 0)
                font: Kirigami.Theme.smallFont
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            objectName: "clockMediaTransportRow"
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Item { Layout.fillWidth: true }

            ToolButton {
                id: shuffleButton
                objectName: "clockMediaShuffle"
                PunchiPointerCursor {}
                visible: !!(root.control && root.control.shuffleSupported)
                checkable: true
                checked: !!(root.control && root.control.shuffle)
                icon.name: "media-playlist-shuffle"
                icon.color: checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                Accessible.name: qsTr("Shuffle")
                PunchiBalloonTooltip {
                    objectName: "clockMediaShuffleTooltip"
                    targetItem: shuffleButton
                    text: shuffleButton.checked ? qsTr("Shuffle: On") : qsTr("Shuffle: Off")
                    visible: shuffleButton.hovered
                }
                onClicked: if (root.control && typeof root.control.toggleShuffle === "function")
                    root.control.toggleShuffle()
                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: shuffleButton.checked
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                        : (shuffleButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                    border.width: shuffleButton.checked || shuffleButton.visualFocus ? 1 : 0
                    border.color: Kirigami.Theme.highlightColor
                }
            }

            ToolButton {
                objectName: "clockMediaPrevious"
                PunchiPointerCursor {}
                icon.name: "media-skip-backward"
                Accessible.name: qsTr("Previous track")
                enabled: !!(root.control && root.control.canPrevious)
                onClicked: if (root.control) root.control.dispatch("previous")
            }

            ToolButton {
                id: playPause
                objectName: "clockMediaPlayPause"
                PunchiPointerCursor {}
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.8
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.0
                icon.name: root.control && root.control.playing ? "media-playback-pause" : "media-playback-start"
                Accessible.name: root.control && root.control.playing ? qsTr("Pause") : qsTr("Play")
                enabled: !!(root.control && root.control.canPlayPause)
                onClicked: if (root.control) root.control.dispatch("play-pause")
                contentItem: Kirigami.Icon {
                    source: playPause.icon.name
                    color: playPause.enabled ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: implicitWidth
                    Accessible.ignored: true
                }
                background: Rectangle {
                    id: primarySurface
                    objectName: "clockMediaPrimarySurface"
                    readonly property real targetRadius: root.control && root.control.playing
                        ? Kirigami.Units.cornerRadius * 2 : height / 2
                    color: playPause.enabled
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                    radius: Kirigami.Units.cornerRadius * 2
                    onTargetRadiusChanged: root.synchronizePrimary()
                    border.width: playPause.activeFocus ? 1 : (playPause.enabled ? 0 : 1)
                    border.color: playPause.activeFocus
                        ? Kirigami.Theme.highlightedTextColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                }
            }

            ToolButton {
                objectName: "clockMediaNext"
                PunchiPointerCursor {}
                icon.name: "media-skip-forward"
                Accessible.name: qsTr("Next track")
                enabled: !!(root.control && root.control.canNext)
                onClicked: if (root.control) root.control.dispatch("next")
            }

            ToolButton {
                id: repeatButton
                objectName: "clockMediaRepeat"
                readonly property string loopState: root.control && root.control.loopState
                    ? String(root.control.loopState) : "none"
                readonly property bool loopActive: loopState !== "none"
                PunchiPointerCursor {}
                visible: !!(root.control && root.control.loopSupported)
                checkable: true
                checked: loopActive
                icon.name: loopState === "track" ? "media-playlist-repeat-song" : "media-playlist-repeat"
                icon.color: loopActive ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                Accessible.name: loopState === "track" ? qsTr("Repeat current track")
                    : (loopState === "playlist" ? qsTr("Repeat all") : qsTr("Repeat off"))
                PunchiBalloonTooltip {
                    objectName: "clockMediaRepeatTooltip"
                    targetItem: repeatButton
                    text: repeatButton.loopState === "track" ? qsTr("Repeat: Current track")
                        : (repeatButton.loopState === "playlist" ? qsTr("Repeat: All") : qsTr("Repeat: Off"))
                    visible: repeatButton.hovered
                }
                onClicked: if (root.control && typeof root.control.cycleLoopState === "function")
                    root.control.cycleLoopState()
                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: repeatButton.loopActive
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                        : (repeatButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                    border.width: repeatButton.loopActive || repeatButton.visualFocus ? 1 : 0
                    border.color: Kirigami.Theme.highlightColor
                }
            }

            Item { Layout.fillWidth: true }
        }
            }
        }
    }

    readonly property bool hasOutputs: !!(root.showOutputSelector && root.outputsService?.outputs?.length)

    // Keep output selection available when PunchiSound is hidden.
    PunchiTopBarSection {
        objectName: "clockMediaOutputSection"
        visible: root.hasOutputs && !equalizerLoader.active
        Layout.fillWidth: true
        Loader {
            Layout.fillWidth: true
            active: root.hasOutputs && !equalizerLoader.active
            sourceComponent: Component {
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Item { Layout.fillWidth: true; Layout.preferredWidth: 0 }
                    Kirigami.Icon {
                        objectName: "clockMediaOutputIcon"
                        readonly property var device: root.outputsService?.activeOutput
                        readonly property bool displayDevice: device?.transport === "hdmi" || device?.iconName === "video-display"
                        source: displayDevice ? "video-display-symbolic" : String(device?.iconName || "audio-volume-high")
                        fallback: displayDevice ? "monitor-symbolic" : "audio-volume-high"
                        isMask: true
                        color: Kirigami.Theme.highlightColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Layout.preferredWidth
                        Accessible.ignored: true
                    }
                    Label {
                        text: qsTr("Audio output")
                        font.weight: Font.Bold
                        color: Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                    }
                    PunchiTopBarOutputCombo {
                        objectName: "clockMediaOutputToggle"
                        service: root.outputsService
                        reducedMotion: root.reducedMotion
                        Accessible.name: qsTr("Select audio output")
                        Layout.fillWidth: false
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 9.5
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 9.5
                        onSettingsRequested: root.audioSettingsRequested()
                    }
                }
            }
        }
    }

    Loader {
        id: equalizerLoader
        Layout.fillHeight: root.expandable
        objectName: "clockMediaEqualizerLoader"
        Layout.fillWidth: true
        active: !!(root.equalizer && root.equalizer.optInEnabled && !root.equalizer.virtualMachine)
        visible: active
        sourceComponent: Component {
            PunchiTopBarMediaEqualizer {
                equalizer: root.equalizer
                audio: root.audio
                outputsService: root.outputsService
                showOutputSelector: root.showOutputSelector
                outputShownAbove: root.hasOutputs && !!root.outputsService.activeFriendlyName
                    && !!root.outputsService.activeOutput?.sinkName
                    && root.outputsService.activeOutput.sinkName === root.equalizer?.targetNodeName
                reducedMotion: root.reducedMotion
                onAudioSettingsRequested: root.audioSettingsRequested()
            }
        }
    }
}
