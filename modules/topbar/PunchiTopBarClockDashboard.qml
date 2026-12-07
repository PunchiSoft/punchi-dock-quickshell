// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Dashboard tab inside the Clock Balloon. Pairs host identity and the compact
// monthly calendar in the left column with system telemetry preview, mini
// MPRIS playback controls, and desktop overview cards in the right column.
GridLayout {
    id: root
    property date now: new Date()
    property var hostInfo: null
    property var media: null
    property var telemetry: null
    property var desktops: null
    property var energy: null
    property string powerProfileShortcut: ""
    property var weather: null
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool reducedMotion: false

    signal tabRequested(int index)
    signal systemMonitorRequested()
    signal powerSettingsRequested()
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal weatherUnitChanged(string unit)

    objectName: "clockDashboardTab"
    readonly property bool wideLayout: width >= Kirigami.Units.gridUnit * 26
    columns: root.wideLayout ? 2 : 1
    columnSpacing: Kirigami.Units.smallSpacing * 1.5
    rowSpacing: Kirigami.Units.smallSpacing * 1.5

    function openCurrentMonth(): void {
        calendar.openCurrentMonth()
    }
    function focusFirst(): void {
        calendar.focusFirst()
    }

    function synchronizePrimary(): void {
        if (!playSurface || !playMorph) return
        if (root.reducedMotion || !root.visible) {
            playMorph.stop()
            playSurface.radius = playSurface.targetRadius
        } else {
            playMorph.to = playSurface.targetRadius
            if (!playMorph.running) playMorph.start()
        }
    }

    onReducedMotionChanged: synchronizePrimary()
    onVisibleChanged: synchronizePrimary()

    SpringAnimation {
        id: playMorph
        target: playSurface
        property: "radius"
        spring: 3.9
        damping: 0.34
        epsilon: 0.1
    }

    ColumnLayout {
        id: leftCol
        Layout.fillWidth: true
        Layout.fillHeight: root.wideLayout
        Layout.minimumWidth: root.wideLayout
            ? Math.max(calendar.calendarWidth + Kirigami.Units.mediumSpacing * 2,
                Kirigami.Units.gridUnit * 13)
            : 0
        Layout.preferredWidth: root.wideLayout ? Math.round(root.width * 0.44) : root.width
        Layout.alignment: Qt.AlignTop
        spacing: Kirigami.Units.smallSpacing * 1.5

        PunchiTopBarSection {
            objectName: "clockDashboardHostCard"
            Layout.fillWidth: true
            clip: true
            padding: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: Kirigami.Units.cornerRadius * 1.5
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                    Layout.alignment: Qt.AlignVCenter

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        source: root.hostInfo && root.hostInfo.logo ? root.hostInfo.logo : "distributor-logo"
                        fallback: "distributor-logo"
                        width: Kirigami.Units.iconSizes.medium
                        height: Kirigami.Units.iconSizes.medium
                        Accessible.ignored: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    Label {
                        objectName: "clockDashboardDistroName"
                        text: root.hostInfo && root.hostInfo.name ? root.hostInfo.name : qsTr("KDE Plasma")
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }

                    Label {
                        objectName: "clockDashboardHostMeta"
                        readonly property string summaryPart: root.hostInfo && root.hostInfo.sessionSummary
                            ? String(root.hostInfo.sessionSummary)
                            : (root.hostInfo && root.hostInfo.sessionName ? String(root.hostInfo.sessionName) : "")
                        text: summaryPart
                        visible: text.length > 0
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                }

                AbstractButton {
                    id: uptimeMonitorButton
                    objectName: "clockDashboardMonitorButton"
                    readonly property string uptimeLabel: root.hostInfo && root.hostInfo.uptimeText
                        ? String(root.hostInfo.uptimeText) : qsTr("System Monitor")
                    PunchiPointerCursor {}
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    leftPadding: Kirigami.Units.smallSpacing * 1.5
                    rightPadding: Kirigami.Units.smallSpacing * 1.5
                    topPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                    bottomPadding: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))
                    implicitWidth: uptimePillLabel.implicitWidth + leftPadding + rightPadding
                    implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.3,
                        uptimePillLabel.implicitHeight + topPadding + bottomPadding)
                    Layout.alignment: Qt.AlignTop
                    Accessible.name: qsTr("Open System Monitor")
                    Accessible.description: uptimeLabel
                    Accessible.role: Accessible.Button
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardMonitorTooltip"
                        targetItem: uptimeMonitorButton
                        text: qsTr("Open System Monitor")
                        visible: uptimeMonitorButton.hovered
                    }
                    onClicked: root.systemMonitorRequested()
                    contentItem: Label {
                        id: uptimePillLabel
                        text: uptimeMonitorButton.uptimeLabel
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: height / 2
                        color: uptimeMonitorButton.pressed
                            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                            : (uptimeMonitorButton.hovered
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                                : Qt.alpha(Kirigami.Theme.highlightColor, 0.12))
                        border.width: 1
                        border.color: uptimeMonitorButton.visualFocus
                            ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.highlightColor, 0.32)
                    }
                }
            }

            GridLayout {
                id: hostGrid
                objectName: "clockDashboardHostGrid"
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [
                        {
                            key: "kernel",
                            label: qsTr("KERNEL"),
                            value: root.hostInfo && root.hostInfo.kernelVersion
                                ? String(root.hostInfo.kernelVersion) : qsTr("—")
                        },
                        {
                            key: "host",
                            label: qsTr("HOST"),
                            value: root.hostInfo && root.hostInfo.hostName
                                ? String(root.hostInfo.hostName) : qsTr("—")
                        },
                        {
                            key: "compositor",
                            label: qsTr("COMPOSITOR"),
                            value: root.hostInfo && root.hostInfo.compositorLabel
                                ? String(root.hostInfo.compositorLabel) : qsTr("—")
                        },
                        {
                            key: "shell",
                            label: qsTr("SHELL"),
                            value: root.hostInfo && root.hostInfo.shellLabel
                                ? String(root.hostInfo.shellLabel) : qsTr("Quickshell")
                        }
                    ]
                    delegate: Rectangle {
                        id: hostTile
                        required property var modelData
                        objectName: "clockDashboardHostTile-" + modelData.key
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: hostTileCol.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: Kirigami.Units.cornerRadius
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                        ColumnLayout {
                            id: hostTileCol
                            anchors.fill: parent
                            anchors.margins: Kirigami.Units.smallSpacing
                            spacing: 1

                            Label {
                                text: hostTile.modelData.label
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                font.weight: Font.DemiBold
                                color: Kirigami.Theme.disabledTextColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }

                            Label {
                                objectName: "clockDashboardHostValue-" + hostTile.modelData.key
                                text: hostTile.modelData.value
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }

        PunchiTopBarSection {
            objectName: "clockDashboardCalendarCard"
            Layout.fillWidth: true
            Layout.fillHeight: root.wideLayout
            clip: true
            padding: Kirigami.Units.mediumSpacing

            PunchiTopBarCalendar {
                id: calendar
                now: root.now
                compact: true
                fillHeight: root.wideLayout
                Layout.fillWidth: true
                Layout.fillHeight: root.wideLayout
            }
        }
    }

    ColumnLayout {
        id: rightCol
        Layout.fillWidth: true
        Layout.minimumWidth: root.wideLayout ? Kirigami.Units.gridUnit * 15 : 0
        Layout.preferredWidth: root.wideLayout ? Math.round(root.width * 0.56) : root.width
        Layout.alignment: Qt.AlignTop
        spacing: Kirigami.Units.smallSpacing * 1.5

        PunchiTopBarSection {
            objectName: "clockDashboardTelemetryCard"
            Layout.fillWidth: true
            padding: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Label {
                    text: qsTr("Telemetry")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                ToolButton {
                    id: openPerformanceBtn
                    objectName: "clockDashboardOpenPerformance"
                    PunchiPointerCursor {}
                    icon.name: "go-next"
                    Accessible.name: qsTr("Open performance details")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardPerformanceTooltip"
                        targetItem: openPerformanceBtn
                        text: qsTr("Performance")
                        visible: openPerformanceBtn.hovered
                    }
                    onClicked: root.tabRequested(1)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [
                        {
                            key: "cpu",
                            label: qsTr("CPU"),
                            value: root.telemetry && root.telemetry.available && root.telemetry.cpuPercent >= 0
                                ? Math.round(root.telemetry.cpuPercent) : -1
                        },
                        {
                            key: "ram",
                            label: qsTr("RAM"),
                            value: root.telemetry && root.telemetry.available && root.telemetry.memoryPercent >= 0
                                ? Math.round(root.telemetry.memoryPercent) : -1
                        },
                        {
                            key: "disk",
                            label: qsTr("Disk"),
                            value: root.telemetry && root.telemetry.available && root.telemetry.rootDiskPercent >= 0
                                ? Math.round(root.telemetry.rootDiskPercent) : -1
                        }
                    ]
                    delegate: ColumnLayout {
                        id: metricCol
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: metricCol.modelData.label
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                color: Kirigami.Theme.disabledTextColor
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                            }
                            Label {
                                text: metricCol.modelData.value >= 0
                                    ? qsTr("%1%").arg(metricCol.modelData.value) : qsTr("—")
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                textFormat: Text.PlainText
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(5, Math.round(Kirigami.Units.smallSpacing * 1.4))
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                            Rectangle {
                                width: metricCol.modelData.value >= 0
                                    ? Math.max(0, Math.min(parent.width,
                                        parent.width * (metricCol.modelData.value / 100)))
                                    : 0
                                height: parent.height
                                radius: parent.radius
                                color: metricCol.modelData.key === "ram"
                                    ? Kirigami.Theme.positiveTextColor
                                    : (metricCol.modelData.key === "disk"
                                        ? Kirigami.Theme.neutralTextColor
                                        : Kirigami.Theme.highlightColor)
                            }
                        }
                    }
                }
            }
        }

        PunchiTopBarPowerProfileCard {
            Layout.fillWidth: true
            energy: root.energy
            shortcutText: root.powerProfileShortcut
            reducedMotion: root.reducedMotion
            onSettingsRequested: root.powerSettingsRequested()
        }

        PunchiTopBarWeatherCard {
            Layout.fillWidth: true
            weather: root.weather
            plasmaWeatherAvailable: root.plasmaWeatherAvailable
            kweatherAvailable: root.kweatherAvailable
            reducedMotion: root.reducedMotion
            onPlasmaWeatherRequested: root.plasmaWeatherRequested()
            onRegionalSettingsRequested: root.regionalSettingsRequested()
            onKweatherRequested: root.kweatherRequested()
            onUnitPreferenceChanged: unit => root.weatherUnitChanged(unit)
        }

        PunchiTopBarSection {
            objectName: "clockDashboardMediaCard"
            Layout.fillWidth: true
            padding: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Item {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                    Layout.preferredHeight: width

                    Image {
                        id: miniArtwork
                        objectName: "clockDashboardMediaArtwork"
                        anchors.fill: parent
                        source: root.visible && root.media ? root.media.artwork : ""
                        sourceSize: Qt.size(Kirigami.Units.gridUnit * 3, Kirigami.Units.gridUnit * 3)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                        Accessible.ignored: true
                    }

                    Kirigami.Icon {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.smallSpacing * 0.5
                        source: "audio-x-generic"
                        visible: miniArtwork.status !== Image.Ready
                        Accessible.ignored: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    Label {
                        objectName: "clockDashboardMediaTitle"
                        text: root.media && root.media.available && root.media.title
                            ? root.media.title : qsTr("No active media")
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }

                    Label {
                        objectName: "clockDashboardMediaSubtitle"
                        text: root.media && root.media.available
                            ? (root.media.artist || root.media.playerName || root.media.statusText)
                            : qsTr("Start a player to control playback")
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                }

                ToolButton {
                    id: openMediaBtn
                    objectName: "clockDashboardOpenMedia"
                    PunchiPointerCursor {}
                    icon.name: "go-next"
                    Accessible.name: qsTr("Open media tab")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardMediaTooltip"
                        targetItem: openMediaBtn
                        text: qsTr("Media")
                        visible: openMediaBtn.hovered
                    }
                    onClicked: root.tabRequested(2)
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Kirigami.Units.smallSpacing

                ToolButton {
                    objectName: "clockDashboardMediaPrevious"
                    PunchiPointerCursor {}
                    icon.name: "media-skip-backward"
                    Accessible.name: qsTr("Previous track")
                    enabled: !!(root.media && root.media.canPrevious)
                    onClicked: if (root.media) root.media.dispatch("previous")
                }

                ToolButton {
                    id: playButton
                    objectName: "clockDashboardMediaPlayPause"
                    PunchiPointerCursor {}
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.4
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 1.9
                    icon.name: root.media && root.media.playing ? "media-playback-pause" : "media-playback-start"
                    Accessible.name: root.media && root.media.playing ? qsTr("Pause") : qsTr("Play")
                    enabled: !!(root.media && root.media.canPlayPause)
                    onClicked: if (root.media) root.media.dispatch("play-pause")
                    contentItem: Kirigami.Icon {
                        source: playButton.icon.name
                        color: playButton.enabled ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        Accessible.ignored: true
                    }
                    background: Rectangle {
                        id: playSurface
                        objectName: "clockDashboardMediaPlaySurface"
                        readonly property real targetRadius: root.media && root.media.playing
                            ? Kirigami.Units.cornerRadius * 1.5 : height / 2
                        color: playButton.enabled
                            ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.10)
                        radius: Kirigami.Units.cornerRadius * 1.5
                        onTargetRadiusChanged: root.synchronizePrimary()
                        border.width: playButton.activeFocus ? 1 : (!playButton.enabled ? 1 : 0)
                        border.color: playButton.activeFocus
                            ? Kirigami.Theme.highlightedTextColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    }
                }

                ToolButton {
                    objectName: "clockDashboardMediaNext"
                    PunchiPointerCursor {}
                    icon.name: "media-skip-forward"
                    Accessible.name: qsTr("Next track")
                    enabled: !!(root.media && root.media.canNext)
                    onClicked: if (root.media) root.media.dispatch("next")
                }
            }
        }

        PunchiTopBarSection {
            objectName: "clockDashboardDesktopsCard"
            Layout.fillWidth: true
            padding: Kirigami.Units.mediumSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Label {
                    text: qsTr("Desktops")
                    font.family: Kirigami.Theme.smallFont.family
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                ToolButton {
                    id: openDesktopsBtn
                    objectName: "clockDashboardOpenDesktops"
                    PunchiPointerCursor {}
                    icon.name: "go-next"
                    Accessible.name: qsTr("Open desktops tab")
                    PunchiBalloonTooltip {
                        objectName: "clockDashboardDesktopsTooltip"
                        targetItem: openDesktopsBtn
                        text: qsTr("Desktops")
                        visible: openDesktopsBtn.hovered
                    }
                    onClicked: root.tabRequested(3)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                visible: !!(root.desktops && root.desktops.desktops && root.desktops.desktops.length > 0)

                Repeater {
                    model: root.desktops && root.desktops.desktops
                        ? root.desktops.desktops.slice(0, 4) : []
                    delegate: ToolButton {
                        id: desktopBtn
                        required property var modelData
                        readonly property bool isCurrent: root.desktops
                            && root.desktops.currentDesktopId === modelData.id
                        readonly property real screenAspectRatio: root.Screen.width > 0 && root.Screen.height > 0
                            ? Math.max(4 / 3, Math.min(21 / 9, root.Screen.width / root.Screen.height))
                            : (16 / 9)
                        readonly property real targetHeight: Math.max(
                            Math.round(Kirigami.Units.gridUnit * 2.8),
                            Math.round((width > 0 ? width : Kirigami.Units.gridUnit * 6.5) / screenAspectRatio))
                        objectName: "clockDashboardDesktopTile-" + modelData.id
                        PunchiPointerCursor {}
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: targetHeight
                        Layout.preferredHeight: targetHeight
                        implicitHeight: targetHeight
                        text: modelData.name || qsTr("Desktop %1").arg(modelData.position || 1)
                        Accessible.name: text
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: isCurrent
                        onClicked: if (root.desktops && typeof root.desktops.switchDesktop === "function")
                            root.desktops.switchDesktop(modelData.id)
                        contentItem: Label {
                            id: desktopTileLabel
                            text: desktopBtn.text
                            font: Kirigami.Theme.smallFont
                            color: desktopBtn.isCurrent ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        background: Rectangle {
                            radius: Kirigami.Units.cornerRadius
                            color: desktopBtn.isCurrent
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                                : (desktopBtn.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                    : Qt.alpha(Kirigami.Theme.backgroundColor, 0.45))
                            border.width: 1
                            border.color: desktopBtn.isCurrent || desktopBtn.visualFocus
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.12)
                        }
                    }
                }
            }

            Label {
                visible: !(root.desktops && root.desktops.desktops && root.desktops.desktops.length > 0)
                text: qsTr("Virtual desktops overview becomes interactive once connected.")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
        }
    }
}
