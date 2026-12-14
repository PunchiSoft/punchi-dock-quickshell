// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

// Segmented 4-tab container hosted inside the top-panel clock PunchiTopBarPopup.
ColumnLayout {
    id: root
    property date now: new Date()
    property var hostInfo: null
    property var media: null
    property var spectrum: null
    property bool mediaSpectrumMulticolor: true
    property string mediaArtworkStyle: "rounded"
    property var telemetry: null
    property var desktops: null
    property var previewWindows: []
    property rect previewScreen: Qt.rect(0, 0, 0, 0)
    property bool desktopCubeAvailable: false
    property var applicationCatalog: null
    property string wallpaperSource: ""
    property var energy: null
    property string powerProfileShortcut: ""
    property bool powerProfileColorEnabled: true
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    property var weather: null
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool reducedMotion: false
    property int currentTab: 0

    signal systemMonitorRequested()
    signal powerSettingsRequested()
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal weatherUnitChanged(string unit)
    signal desktopOverviewRequested()
    signal desktopCubeRequested()
    signal desktopSettingsRequested()
    signal desktopWindowActivateRequested(string winId, string desktopId)

    objectName: "topBarClockBalloon"
    spacing: Kirigami.Units.smallSpacing * 1.5

    function openCurrentMonth(): void {
        dashboardTab.openCurrentMonth()
    }
    function focusFirst(): void {
        if (root.currentTab === 0) dashboardTab.focusFirst()
        else tabBar.forceActiveFocus(Qt.PopupFocusReason)
    }

    Rectangle {
        id: tabBar
        objectName: "clockBalloonTabBar"
        readonly property real barHeight: Math.max(
            Math.round(Kirigami.Units.gridUnit * 1.7),
            tabRow.implicitHeight + 4)
        Layout.fillWidth: true
        Layout.minimumHeight: barHeight
        Layout.preferredHeight: barHeight
        implicitHeight: barHeight
        radius: Kirigami.Units.cornerRadius * 1.5
        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        RowLayout {
            id: tabRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            spacing: 2

            Repeater {
                model: [
                    { id: 0, label: qsTr("Dashboard"), obj: "clockBalloonTab-dashboard" },
                    { id: 1, label: qsTr("Performance"), obj: "clockBalloonTab-performance" },
                    { id: 2, label: qsTr("Media"), obj: "clockBalloonTab-media" },
                    { id: 3, label: qsTr("Desktops"), obj: "clockBalloonTab-desktops" }
                ]
                delegate: ToolButton {
                    id: tabButton
                    required property var modelData
                    readonly property bool selectedTab: root.currentTab === modelData.id
                    objectName: modelData.obj
                    PunchiPointerCursor {}
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: implicitHeight
                    checkable: true
                    checked: selectedTab
                    text: modelData.label
                    font: Kirigami.Theme.smallFont
                    topPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                    bottomPadding: Math.round(Kirigami.Units.smallSpacing * 0.75)
                    leftPadding: Kirigami.Units.smallSpacing
                    rightPadding: Kirigami.Units.smallSpacing
                    implicitWidth: tabLabel.implicitWidth + leftPadding + rightPadding
                    implicitHeight: Math.max(
                        Math.round(Kirigami.Units.gridUnit * 1.45),
                        tabLabel.implicitHeight + topPadding + bottomPadding)
                    Accessible.name: modelData.label
                    Accessible.role: Accessible.PageTab
                    Accessible.checked: selectedTab
                    onClicked: root.currentTab = modelData.id
                    contentItem: Label {
                        id: tabLabel
                        text: tabButton.text
                        font.family: tabButton.font.family
                        font.pointSize: tabButton.font.pointSize
                        font.weight: tabButton.selectedTab ? Font.DemiBold : Font.Normal
                        color: tabButton.selectedTab ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    background: Rectangle {
                        radius: Math.max(2, Kirigami.Units.cornerRadius)
                        color: tabButton.selectedTab
                            ? Kirigami.Theme.backgroundColor
                            : (tabButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                        border.width: tabButton.selectedTab || tabButton.visualFocus ? 1 : 0
                        border.color: tabButton.visualFocus
                            ? Kirigami.Theme.focusColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    }
                }
            }
        }
    }

    Item {
        id: tabViewport
        Layout.fillWidth: true
        implicitHeight: Math.max(
            dashboardTab.visible ? dashboardTab.implicitHeight : 0,
            performanceTab.visible ? performanceTab.implicitHeight : 0,
            mediaTab.visible ? mediaTab.implicitHeight : 0,
            desktopsTab.visible ? desktopsTab.implicitHeight : 0)

        Behavior on implicitHeight {
            enabled: !root.reducedMotion && Kirigami.Units.longDuration > 0
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: PunchiMotion.drawer
            }
        }

        PunchiTopBarClockDashboard {
            id: dashboardTab
            width: tabViewport.width
            visible: root.currentTab === 0
            now: root.now
            hostInfo: root.hostInfo
            telemetry: root.telemetry
            energy: root.energy
            powerProfileShortcut: root.powerProfileShortcut
            powerProfileColorEnabled: root.powerProfileColorEnabled
            powerSaverColor: root.powerSaverColor
            balancedColor: root.balancedColor
            performanceColor: root.performanceColor
            weather: root.weather
            plasmaWeatherAvailable: root.plasmaWeatherAvailable
            kweatherAvailable: root.kweatherAvailable
            reducedMotion: root.reducedMotion
            onTabRequested: index => { root.currentTab = index }
            onSystemMonitorRequested: root.systemMonitorRequested()
            onPowerSettingsRequested: root.powerSettingsRequested()
            onPlasmaWeatherRequested: root.plasmaWeatherRequested()
            onRegionalSettingsRequested: root.regionalSettingsRequested()
            onKweatherRequested: root.kweatherRequested()
            onWeatherUnitChanged: unit => root.weatherUnitChanged(unit)
        }

        PunchiTopBarClockPerformance {
            id: performanceTab
            width: tabViewport.width
            visible: root.currentTab === 1
            telemetry: root.telemetry
            energy: root.energy
            powerProfileShortcut: root.powerProfileShortcut
            powerProfileColorEnabled: root.powerProfileColorEnabled
            powerSaverColor: root.powerSaverColor
            balancedColor: root.balancedColor
            performanceColor: root.performanceColor
            reducedMotion: root.reducedMotion
            onSystemMonitorRequested: root.systemMonitorRequested()
            onPowerSettingsRequested: root.powerSettingsRequested()
        }

        PunchiTopBarClockMedia {
            id: mediaTab
            width: tabViewport.width
            visible: root.currentTab === 2
            control: root.media
            spectrum: root.spectrum
            multicolorSpectrum: root.mediaSpectrumMulticolor
            artworkStyle: root.mediaArtworkStyle
            reducedMotion: root.reducedMotion
        }

        PunchiTopBarClockDesktops {
            id: desktopsTab
            width: tabViewport.width
            visible: root.currentTab === 3
            desktops: root.desktops
            previewWindows: root.previewWindows
            previewScreen: root.previewScreen
            desktopCubeAvailable: root.desktopCubeAvailable
            applicationCatalog: root.applicationCatalog
            wallpaperSource: root.wallpaperSource
            reducedMotion: root.reducedMotion
            onOverviewRequested: root.desktopOverviewRequested()
            onCubeRequested: root.desktopCubeRequested()
            onSettingsRequested: root.desktopSettingsRequested()
            onWindowActivateRequested: function(winId, desktopId) {
                root.desktopWindowActivateRequested(winId, desktopId)
            }
        }
    }
}
