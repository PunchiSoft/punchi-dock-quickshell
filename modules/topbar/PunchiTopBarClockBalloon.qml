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
    property var equalizer: null
    property var audio: null
    property var audioOutputs: null
    property bool showOutputSelector: true
    property bool mediaSpectrumMulticolor: true
    property string mediaArtworkStyle: "rounded"
    property var performanceAlerts: ({})
    property string mediaLayout: "classic"
    property var telemetry: null
    property var desktops: null
    property var previewWindows: []
    property rect previewScreen: Qt.rect(0, 0, 0, 0)
    property bool desktopCubeAvailable: false
    property var applicationCatalog: null
    property string wallpaperSource: ""
    property var energy: null
    property var holidays: null
    property string powerProfileShortcut: ""
    property bool powerProfileColorEnabled: true
    property string powerSaverColor: "blue"
    property string balancedColor: "normal"
    property string performanceColor: "red"
    property var weather: null
    property bool plasmaWeatherAvailable: false
    property bool kweatherAvailable: false
    property bool hostActive: true
    property bool reducedMotion: false
    property int currentTab: 0
    property Item overlayParent: null
    property real overlayScrollY: 0
    property bool weatherPickerOpen: false
    property Item weatherPickerAnchor: null
    property int overlayLayoutRevision: 0

    signal systemMonitorRequested()
    signal powerSettingsRequested()
    signal audioSettingsRequested()
    signal plasmaWeatherRequested()
    signal regionalSettingsRequested()
    signal kweatherRequested()
    signal weatherUnitChanged(string unit)
    signal desktopOverviewRequested()
    signal desktopCubeRequested()
    signal desktopSettingsRequested()
    signal desktopWindowActivateRequested(string winId, string desktopId)
    signal settingsRequested(string section)

    objectName: "topBarClockBalloon"
    spacing: Kirigami.Units.smallSpacing * 1.5

    function openCurrentMonth(): void {
        dashboardTab.openCurrentMonth()
    }
    function focusFirst(): void {
        if (root.currentTab === 0) dashboardTab.focusFirst()
        else tabBar.forceActiveFocus(Qt.PopupFocusReason)
    }

    function toggleWeatherPicker(anchor: Item): void {
        if (root.weatherPickerOpen && root.weatherPickerAnchor === anchor) {
            root.closeWeatherPicker(true)
            return
        }
        root.weatherPickerAnchor = anchor
        root.weatherPickerOpen = true
        root.overlayLayoutRevision += 1
    }

    function closeWeatherPicker(restoreFocus: bool): void {
        if (!root.weatherPickerOpen)
            return
        const previousAnchor = root.weatherPickerAnchor
        root.weatherPickerOpen = false
        root.weatherPickerAnchor = null
        if (restoreFocus && root.hostActive && root.currentTab === 0) {
            Qt.callLater(function() {
                if (dashboardTab)
                    dashboardTab.focusWeatherTrigger(previousAnchor)
            })
        }
    }

    onCurrentTabChanged: {
        if (root.currentTab !== 0 && root.weatherPickerOpen)
            root.closeWeatherPicker(false)
    }

    onHostActiveChanged: {
        if (!root.hostActive && root.weatherPickerOpen)
            root.closeWeatherPicker(false)
    }

    onOverlayScrollYChanged: {
        if (!root.weatherPickerOpen)
            return
        root.overlayLayoutRevision += 1
    }

    RowLayout {
        id: headerRow
        objectName: "clockBalloonHeaderRow"
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing * 1.5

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
                    delegate: AbstractButton {
                        id: tabButton
                        required property var modelData
                        readonly property bool selectedTab: root.currentTab === modelData.id
                        objectName: modelData.obj
                        PunchiPointerCursor {}
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: implicitHeight
                        hoverEnabled: true
                        focusPolicy: Qt.StrongFocus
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
                        contentItem: Item {
                            implicitWidth: tabLabel.implicitWidth
                            implicitHeight: tabLabel.implicitHeight
                            Label {
                                id: tabLabel
                                objectName: tabButton.modelData.obj + "-label"
                                anchors.centerIn: parent
                                width: Math.min(parent.width, implicitWidth)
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

        ToolButton {
            id: balloonSettingsButton
            objectName: "clockBalloonSettingsButton"
            readonly property string settingsLabel: qsTr("Dashboard settings")
            PunchiPointerCursor {}
            Layout.minimumWidth: tabBar.barHeight
            Layout.preferredWidth: tabBar.barHeight
            Layout.minimumHeight: tabBar.barHeight
            Layout.preferredHeight: tabBar.barHeight
            Layout.alignment: Qt.AlignVCenter
            display: AbstractButton.IconOnly
            flat: true
            icon.name: "settings-configure"
            icon.width: Kirigami.Units.iconSizes.small
            icon.height: Kirigami.Units.iconSizes.small
            Accessible.role: Accessible.Button
            Accessible.name: settingsLabel
            onClicked: root.settingsRequested("dashboard")
            Keys.onReturnPressed: root.settingsRequested("dashboard")
            Keys.onEnterPressed: root.settingsRequested("dashboard")
            contentItem: Item {
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: Kirigami.Units.iconSizes.small
                    source: "settings-configure"
                    color: balloonSettingsButton.hovered || balloonSettingsButton.visualFocus
                        ? Kirigami.Theme.textColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.85)
                    Accessible.ignored: true
                }
            }
            background: Rectangle {
                radius: tabBar.radius
                color: balloonSettingsButton.down
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                    : (balloonSettingsButton.hovered
                        ? Qt.alpha(Kirigami.Theme.textColor, 0.12)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.06))
                border.width: 1
                border.color: balloonSettingsButton.visualFocus
                    ? Kirigami.Theme.focusColor
                    : (balloonSettingsButton.hovered
                        ? Qt.alpha(Kirigami.Theme.textColor, 0.22)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.12))
            }
            PunchiBalloonTooltip {
                objectName: "clockBalloonSettingsTooltip"
                targetItem: balloonSettingsButton
                text: balloonSettingsButton.settingsLabel
                textFormat: Text.PlainText
                visible: balloonSettingsButton.hovered
            }
        }
    }

    Item {
        id: tabViewport
        Layout.fillWidth: true
        // Dashboard (dashboardTab) is the single source of truth for balloon height
        // so switching across all four tabs never shifts the bottom edge.
        // Latch the active Dashboard height while hidden so child visibility
        // toggles inside Dashboard never drift the frame by a few pixels.
        property real latchedDashboardHeight: 0
        implicitHeight: root.currentTab === 0
            ? dashboardTab.implicitHeight
            : (tabViewport.latchedDashboardHeight > 0
                ? tabViewport.latchedDashboardHeight
                : dashboardTab.implicitHeight)
        function syncDashboardHeight(): void {
            if (root.currentTab === 0 && dashboardTab.implicitHeight > 0)
                tabViewport.latchedDashboardHeight = dashboardTab.implicitHeight
        }
        onWidthChanged: {
            tabViewport.latchedDashboardHeight = 0
            tabViewport.syncDashboardHeight()
        }
        Component.onCompleted: tabViewport.syncDashboardHeight()
        Connections {
            target: dashboardTab
            function onImplicitHeightChanged(): void { tabViewport.syncDashboardHeight() }
        }
        Connections {
            target: root
            function onCurrentTabChanged(): void { tabViewport.syncDashboardHeight() }
        }

        PunchiTopBarClockDashboard {
            id: dashboardTab
            width: tabViewport.width
            visible: root.currentTab === 0
            now: root.now
            hostInfo: root.hostInfo
            telemetry: root.telemetry
            energy: root.energy
            holidays: root.holidays
            powerProfileShortcut: root.powerProfileShortcut
            powerProfileColorEnabled: root.powerProfileColorEnabled
            powerSaverColor: root.powerSaverColor
            balancedColor: root.balancedColor
            performanceColor: root.performanceColor
            weather: root.weather
            plasmaWeatherAvailable: root.plasmaWeatherAvailable
            kweatherAvailable: root.kweatherAvailable
            hostActive: root.hostActive && root.currentTab === 0
            reducedMotion: root.reducedMotion
            weatherPickerOpen: root.weatherPickerOpen
            onWeatherPickerToggleRequested: anchor => root.toggleWeatherPicker(anchor)
            onTabRequested: index => { root.currentTab = index }
            onSystemMonitorRequested: root.systemMonitorRequested()
            onPowerSettingsRequested: root.powerSettingsRequested()
            onPlasmaWeatherRequested: root.plasmaWeatherRequested()
            onRegionalSettingsRequested: root.regionalSettingsRequested()
            onKweatherRequested: root.kweatherRequested()
            onWeatherUnitChanged: unit => root.weatherUnitChanged(unit)
        }

        Flickable {
            id: performanceScroll
            objectName: "clockPerformanceScroll"
            anchors.fill: parent
            visible: root.currentTab === 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: performanceTab.height
            interactive: contentHeight > height + 1
            onVisibleChanged: if (!visible) contentY = 0
            PunchiTopBarClockPerformance {
                id: performanceTab
                alertPreferences: root.performanceAlerts
                width: performanceScroll.width
                height: expandable ? Math.max(implicitHeight, performanceScroll.height) : implicitHeight
                visible: performanceScroll.visible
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
        }

        Flickable {
            id: mediaScroll
            objectName: "clockMediaScroll"
            anchors.fill: parent
            visible: root.currentTab === 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: mediaTab.height
            interactive: contentHeight > height + 1
            onVisibleChanged: if (!visible) contentY = 0
            PunchiTopBarClockMedia {
                id: mediaTab
                width: mediaScroll.width
                height: expandable ? Math.max(implicitHeight, mediaScroll.height) : implicitHeight
                visible: mediaScroll.visible
                control: root.media
                spectrum: root.spectrum
                equalizer: root.equalizer
                audio: root.audio
                outputsService: root.audioOutputs
                showOutputSelector: root.showOutputSelector
                onAudioSettingsRequested: root.audioSettingsRequested()
                multicolorSpectrum: root.mediaSpectrumMulticolor
                artworkStyle: root.mediaArtworkStyle
                mediaLayout: root.mediaLayout
                reducedMotion: root.reducedMotion
            }
        }

        Flickable {
            id: desktopsScroll
            objectName: "clockDesktopsScroll"
            anchors.fill: parent
            visible: root.currentTab === 3
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: desktopsTab.height
            interactive: contentHeight > height + 1
            onVisibleChanged: if (!visible) contentY = 0
            PunchiTopBarClockDesktops {
                id: desktopsTab
                width: desktopsScroll.width
                height: selectedDesktopWindows.length ? Math.max(implicitHeight, desktopsScroll.height) : implicitHeight
                visible: desktopsScroll.visible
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

        // Passive, non-sizing overlay hosting the on-demand city search drop-down.
        // Uses overlayParent (outside clockPopupFlickable) when hosted in the top bar
        // and falls back to tabViewport when instantiated standalone in tests.
        Item {
            id: weatherPickerOverlay
            objectName: "clockDashboardWeatherPickerOverlay"
            parent: root.overlayParent ? root.overlayParent : tabViewport
            anchors.fill: parent
            z: 50
            visible: weatherPickerLoader.active
            readonly property bool isDarkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5

            // Theme-aware translucent scrim (flat color, zero offscreen blur overhead).
            Rectangle {
                id: weatherPickerScrim
                objectName: "clockDashboardWeatherPickerScrim"
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius * 1.5
                color: weatherPickerOverlay.isDarkTheme
                    ? Qt.rgba(0, 0, 0, 0.56)
                    : Qt.rgba(0, 0, 0, 0.28)
            }

            MouseArea {
                objectName: "clockDashboardWeatherPickerBackdrop"
                anchors.fill: parent
                enabled: weatherPickerLoader.active
                acceptedButtons: Qt.AllButtons
                onClicked: function(mouse) {
                    mouse.accepted = true
                    root.closeWeatherPicker(false)
                }
            }

            Loader {
                id: weatherPickerLoader
                objectName: "clockDashboardWeatherPickerLoader"
                x: 0
                y: 0
                active: root.weatherPickerOpen && root.hostActive && root.currentTab === 0
                sourceComponent: Component {
                    PunchiTopBarWeatherPicker {
                        weather: root.weather
                        anchorItem: root.weatherPickerAnchor
                        overlayBounds: weatherPickerOverlay
                        layoutRevision: root.overlayLayoutRevision
                        configured: !!(root.weather && root.weather.configured === true)
                        unitMode: root.weather && root.weather.unitMode
                            ? String(root.weather.unitMode) : "system"
                        plasmaWeatherAvailable: root.plasmaWeatherAvailable
                        kweatherAvailable: root.kweatherAvailable
                        hostActive: root.hostActive && root.currentTab === 0
                        reducedMotion: root.reducedMotion
                        onDismissRequested: restoreFocus => root.closeWeatherPicker(restoreFocus)
                        onPlasmaWeatherRequested: {
                            root.closeWeatherPicker(false)
                            root.plasmaWeatherRequested()
                        }
                        onRegionalSettingsRequested: {
                            root.closeWeatherPicker(false)
                            root.regionalSettingsRequested()
                        }
                        onKweatherRequested: {
                            root.closeWeatherPicker(false)
                            root.kweatherRequested()
                        }
                        onUnitPreferenceChanged: unit => root.weatherUnitChanged(unit)
                    }
                }
            }
        }
    }
}
