// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiControlCenterItems.js" as PunchiControlCenterItems
import "../../config/PunchiMotion.js" as PunchiMotion

// Compact quick-controls card: connectivity and Do Not Disturb first, then
// brightness and volume bands, then media and removable storage only when their
// providers have content. Each group keeps the KDE settings access beside the
// control it configures; the card scrolls instead of growing past the screen.
RowLayout {
    id: root
    property string layout: "compact"
    property bool split: false
    property real primaryWidth: Kirigami.Units.gridUnit * 21
    onSplitChanged: Qt.callLater(root.reconcilePlacementFocus)
    onLayoutChanged: Qt.callLater(root.reconcilePlacementFocus)
    property var entries: []
    property var omittedEntries: ({})
    signal entryRequested(string id, Item anchor)
    signal screenCaptureRequested(bool recording)
    signal displayOsdRequested()
    signal quickAppLaunchRequested(string desktopId)
    signal quickAppPinRequested(string desktopId)
    signal quickAppContextRequested(string desktopId, string title, Item anchor, point position, int focusReason)
    property bool screenCaptureAvailable: false
    property bool displayOsdAvailable: false
    property bool multipleScreens: false
    property var pinnedApps: []
    property bool manageNetworkScanning: true
    property var controls: null
    property var itemModes: ({})
    property bool showAll: false
    property bool notificationsEnabled: false
    property bool notificationsRequested: false
    property bool notificationsActive: false
    property var notificationEntries: []
    property int notificationUnreadCount: 0
    signal panelSettingsRequested()
    signal notificationRemoveRequested(int id)
    signal notificationClearAllRequested()
    signal notificationActivateRequested(
        int id, string desktopEntry, bool invokeDefault, bool isLive,
        string appName, string appIcon, bool appIconIsFile)
    signal enableNotificationFallbackRequested()
    function sectionVisible(id: string, relevant: bool): bool {
        if (id === "desktopPeek" && !root.controls?.desktopPeek?.available) return false
        if (id === "display" && !root.displayOsdAvailable) return false
        if (id === "airplane") {
            if (!root.controls?.airplaneMode?.available) return false
            if (!PunchiControlCenterItems.forced(root.itemModes, root.showAll, "airplane")
                    && PunchiControlCenterItems.mode(root.itemModes, "wifi") === "disabled"
                    && PunchiControlCenterItems.mode(root.itemModes, "bluetooth") === "disabled")
                return false
        }
        if (id === "hotspot" && !root.controls?.network?.hotspotSupported) return false
        return PunchiControlCenterItems.visible(root.itemModes, root.showAll, id, relevant)
            && (root.sectionForced(id) || !root.omittedEntries[id])
    }
    function sectionForced(id: string): bool {
        return PunchiControlCenterItems.forced(root.itemModes, root.showAll, id)
    }
    function reconcileVisibility(): void {
        if (root.detailOpen && (root.detailSection === "network" || root.detailSection === "bluetooth")
                && !root.sectionVisible(root.detailSection === "network" ? "wifi" : "bluetooth", true))
            root.resetDetail()
        if (root.storageDrawerOpen && !root.sectionVisible("storage", true))
            root.closeStorageDrawer()
        if (root.visible && root.Window.active) root.focusFirst()
    }
    function reconcilePlacementFocus(): void {
        const focused = root.Window.window ? root.Window.window.activeFocusItem : null
        if (root.visible && root.enabled && root.Window.active && (!focused || !focused.visible))
            root.focusFirst()
    }
    onOmittedEntriesChanged: Qt.callLater(root.reconcilePlacementFocus)
    onItemModesChanged: Qt.callLater(root.reconcileVisibility)
    onShowAllChanged: Qt.callLater(root.reconcileVisibility)
    property real maximumHeight: Kirigami.Units.gridUnit * 24
    // The selected size profile: Small always stacks Wi-Fi and Bluetooth;
    // Full height fills the available card area even with little content.
    property bool singleColumn: false
    property bool fillHeight: false
    property bool reducedMotion: false
    signal settingsRequested(string module)
    signal bluetoothPairingRequested()
    objectName: "topBarControlsCard"
    spacing: Kirigami.Units.largeSpacing
    implicitHeight: Math.max(flick.implicitHeight, root.split ? secondary.implicitHeight : 0)
    readonly property int connectivityColumns: root.singleColumn ? 1
        : (root.split ? root.primaryWidth : root.width) >= Kirigami.Units.gridUnit * 9 * 2 + Kirigami.Units.smallSpacing ? 2 : 1
    property string detailSection: ""
    property bool detailOpen: false
    property bool resettingDetail: false
    property rect detailOrigin
    property real detailProgress: root.detailOpen ? 1 : 0
    property bool storageDrawerOpen: false
    property bool resettingStorageDrawer: false
    property real storageDrawerProgress: root.storageDrawerOpen ? 1 : 0
    Keys.onEscapePressed: event => {
        if (root.detailOpen) root.closeDetail()
        else if (root.storageDrawerOpen) root.closeStorageDrawer()
        else event.accepted = false
    }
    Behavior on detailProgress {
        enabled: !root.reducedMotion && !root.resettingDetail
        NumberAnimation {
            duration: Kirigami.Units.longDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: PunchiMotion.move
        }
    }
    Behavior on storageDrawerProgress {
        enabled: !root.reducedMotion && !root.resettingStorageDrawer
        NumberAnimation {
            // Match the app's shared OutElastic rebound used by popups and tile paging.
            duration: Math.round(Kirigami.Units.longDuration * 1.6)
            easing.type: PunchiMotion.referenceOutElastic
            easing.amplitude: PunchiMotion.expansionElasticAmplitude
            easing.period: PunchiMotion.expansionElasticPeriod
        }
    }
    function keepFocusedControlVisible(): void {
        if (!root.visible || !root.Window.active || !root.Window.window) return
        const item = root.Window.window.activeFocusItem
        if (!item) return
        for (const viewport of [flick, secondary]) {
            let ancestor = item.parent
            while (ancestor && ancestor !== viewport.contentItem) ancestor = ancestor.parent
            if (!ancestor) continue
            const y = item.mapToItem(viewport.contentItem, 0, 0).y
            const next = y < viewport.contentY ? y
                : Math.max(viewport.contentY, y + item.height - viewport.height)
            viewport.contentY = Math.max(0, Math.min(next, viewport.contentHeight - viewport.height))
        }
    }
    readonly property Connections focusScrolling: Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() { Qt.callLater(root.keepFocusedControlVisible) }
    }
    function showDetail(section: string, tile: Item): void {
        if (root.storageDrawerOpen) {
            root.resettingStorageDrawer = true
            root.storageDrawerOpen = false
            root.resettingStorageDrawer = false
        }
        const origin = tile.mapToItem(flick, 0, 0)
        root.detailOrigin = Qt.rect(origin.x, origin.y, tile.width, tile.height)
        root.forceActiveFocus(Qt.PopupFocusReason)
        root.detailSection = section
        root.detailOpen = true
        root.setNetworkScanning(section === "network")
    }
    function toggleStorageDrawer(): void {
        if (root.detailOpen) return
        if (root.storageDrawerOpen) {
            root.closeStorageDrawer()
            return
        }
        flick.latchedClosedHeight = body.implicitHeight
        flick.contentY = 0
        root.storageDrawerOpen = true
        Qt.callLater(function() {
            if (root.storageDrawerOpen && root.Window.active)
                storageDrawer.focusFirst()
        })
    }
    function closeStorageDrawer(): void {
        if (!root.storageDrawerOpen) return
        root.storageDrawerOpen = false
        if (root.Window.active && !tiles.focusTileById("storage"))
            root.focusFirst()
    }
    function resetDetail(): void {
        root.setNetworkScanning(false)
        quickAppPicker.resetSearch()
        root.resettingDetail = true
        root.detailSection = ""
        root.detailOpen = false
        root.resettingDetail = false
        root.resettingStorageDrawer = true
        root.storageDrawerOpen = false
        root.resettingStorageDrawer = false
    }
    function closeDetail(): void {
        root.setNetworkScanning(false)
        quickAppPicker.resetSearch()
        root.detailOpen = false
        root.restoreDetailFocus()
    }
    // Quickshell only exposes known networks while the scanner is off. Keep it
    // running exactly while the Wi-Fi detail is open, including a device that
    // appears after the detail was opened.
    function setNetworkScanning(enabled: bool): void {
        if (!root.manageNetworkScanning || !root.controls || !root.controls.network) return
        root.controls.network.setScanning(enabled)
    }
    function restoreDetailFocus(): void {
        if (root.detailOpen || root.detailProgress !== 0 || root.detailSection.length === 0) return
        const prev = root.detailSection
        root.detailSection = ""
        if (prev === "bluetooth" && root.sectionVisible("bluetooth", true)) bluetooth.focusDetails()
        else if (prev === "network" && root.sectionVisible("wifi", true)) wifi.focusDetails()
        else if (prev === "addApp" && tiles.focusFirst()) return
        else root.focusFirst()
    }
    onDetailProgressChanged: {
        if (root.detailOpen && root.detailProgress === 1) {
            if (root.detailSection === "addApp") quickAppPicker.focusFirst()
            else detail.focusFirst()
        }
        root.restoreDetailFocus()
    }
    readonly property Connections networkState: Connections {
        target: root.controls ? root.controls.network : null
        function onDevicePresentChanged() {
            if (root.detailOpen && root.detailSection === "network")
                root.setNetworkScanning(root.controls.network.devicePresent === true
                    && root.controls.network.enabled === true)
        }
        function onEnabledChanged() {
            if (root.detailOpen && root.detailSection === "network")
                root.setNetworkScanning(root.controls.network.enabled === true)
        }
    }
    function resetTransientResults(): void {
        if (root.controls && root.controls.storage && !root.controls.storage.pending)
            root.controls.storage.clearResult()
    }
    function focusFirst(): void {
        if (root.detailOpen) {
            if (root.detailSection === "addApp") quickAppPicker.focusFirst()
            else detail.focusFirst()
        }
        else if (root.storageDrawerOpen) storageDrawer.focusFirst()
        else if (wifiTile.visible && wifi.control && wifi.control.actionEnabled) wifi.focusFirst()
        else if (bluetoothTile.visible && bluetooth.control && bluetooth.control.actionEnabled) bluetooth.focusFirst()
        else if (tiles.focusFirst()) return
        else if (brightnessSection.visible && brightness.ready) brightness.focusFirst()
        else if (volumeSection.visible && volume.control && volume.control.ready) volume.focusFirst()
        else if (settingsButton.visible) settingsButton.forceActiveFocus(Qt.PopupFocusReason)
        else root.forceActiveFocus(Qt.PopupFocusReason)
    }
    Flickable {
        id: flick
        objectName: "topBarControlsFlickable"
        Layout.fillWidth: true
        Layout.preferredWidth: root.primaryWidth
        Layout.maximumWidth: root.primaryWidth
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignTop
        Layout.preferredHeight: implicitHeight
        readonly property bool drawerActiveOrAnimating: root.storageDrawerOpen
            || root.storageDrawerProgress > 0.001
        property real latchedClosedHeight: 0
        readonly property real closedContentHeight: flick.drawerActiveOrAnimating
            ? flick.latchedClosedHeight : body.implicitHeight
        readonly property real detailMinimumHeight: root.detailSection.length > 0
            ? Math.max(flick.closedContentHeight, Kirigami.Units.gridUnit * 22)
            : flick.closedContentHeight
        implicitHeight: root.fillHeight ? root.maximumHeight
            : Math.min(flick.detailMinimumHeight, root.maximumHeight)
        contentWidth: width
        contentHeight: flick.closedContentHeight
        clip: true
        interactive: !root.detailOpen && !flick.drawerActiveOrAnimating && contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: PunchiVerticalScrollBar {
            id: flickScrollBar
            objectName: "topBarControlsScrollBar"
            readonly property bool notificationsOwnsScroll: root.split
                && notificationsSection.visible
                && flick.nonNotificationHeight <= root.maximumHeight
            policy: (flick.drawerActiveOrAnimating || notificationsOwnsScroll)
                ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
        }
        readonly property real nonNotificationHeight: {
            let used = 0
            if (connectivityGrid.visible) used += connectivityGrid.implicitHeight + body.spacing
            if (tiles.visible) used += tiles.implicitHeight + body.spacing
            if (themeSection.visible) used += themeSection.implicitHeight + body.spacing
            if (brightnessSection.visible) used += brightnessSection.implicitHeight + body.spacing
            if (volumeSection.visible) used += volumeSection.implicitHeight + body.spacing
            if (settingsButton.visible) used += settingsButton.implicitHeight + body.spacing
            return used
        }
        readonly property real notificationsMaxListHeight: {
            const chrome = controlCenterNotifications.chromeHeight + notificationsSection.padding * 2
            const remaining = root.maximumHeight - flick.nonNotificationHeight - chrome
            return Math.max(Kirigami.Units.gridUnit * 4, Math.floor(remaining))
        }
        ColumnLayout {
            id: body
            objectName: "topBarControlsBody"
            width: Math.max(0, flick.width - flickScrollBar.clearance)
            opacity: 1 - root.detailProgress
            visible: root.detailProgress < 1
            enabled: root.detailSection.length === 0
            spacing: Kirigami.Units.smallSpacing
            GridLayout {
                id: connectivityGrid
                objectName: "topBarConnectivitySection"
                visible: root.sectionVisible("wifi", true) || root.sectionVisible("bluetooth", true)
                Layout.fillWidth: true
                columns: root.connectivityColumns
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                PunchiTopBarSection {
                    id: wifiTile
                    objectName: "topBarWifiSection"
                    visible: root.sectionVisible("wifi", true)
                    Layout.fillWidth: true
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                    interactive: true
                    primaryFocused: wifi.primaryFocused
                    primaryPressed: wifi.primaryPressed
                    onDetailsRequested: wifi.activatePrimary()
                    PunchiTopBarWifiControl {
                        id: wifi
                        Layout.fillWidth: true
                        compact: true
                        sectionEmphasis: true
                        control: root.controls ? root.controls.network : null
                        onSettingsRequested: root.settingsRequested("network")
                        onDetailsRequested: root.showDetail("network", wifiTile)
                    }
                }
                PunchiTopBarSection {
                    id: bluetoothTile
                    objectName: "topBarBluetoothSection"
                    visible: root.sectionVisible("bluetooth", true)
                    Layout.fillWidth: true
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                    interactive: true
                    primaryFocused: bluetooth.primaryFocused
                    primaryPressed: bluetooth.primaryPressed
                    onDetailsRequested: bluetooth.detailsRequested()
                    PunchiTopBarBluetoothControl {
                        id: bluetooth
                        Layout.fillWidth: true
                        compact: true
                        sectionEmphasis: true
                        control: root.controls ? root.controls.bluetooth : null
                        onSettingsRequested: root.settingsRequested("bluetooth")
                        onPairRequested: root.bluetoothPairingRequested()
                        onDetailsRequested: root.showDetail("bluetooth", bluetoothTile)
                    }
                }
            }
            PunchiControlCenterTiles {
                id: tiles
                Layout.fillWidth: true
                entries: root.entries
                omittedEntries: root.omittedEntries
                itemModes: root.itemModes
                showAll: root.showAll
                screenCaptureAvailable: root.screenCaptureAvailable
                displayOsdAvailable: root.displayOsdAvailable
                displayRelevant: root.multipleScreens
                pinnedApps: root.pinnedApps
                applicationCatalog: root.controls ? root.controls.applicationCatalog : null
                storageDeviceCount: root.controls && root.controls.storage
                    ? root.controls.storage.devices.length : 0
                dndControl: root.controls ? root.controls.dnd : null
                desktopPeek: root.controls && root.controls.desktopPeek ? root.controls.desktopPeek : null
                storageDrawerOpen: root.storageDrawerOpen
                energyControl: root.controls ? root.controls.energy : null
                airplaneControl: root.controls ? root.controls.airplaneMode : null
                networkControl: root.controls ? root.controls.network : null
                reducedMotion: root.reducedMotion
                onEntryRequested: function(id, anchor) { root.entryRequested(id, anchor) }
                onStorageDrawerRequested: root.toggleStorageDrawer()
                onScreenCaptureRequested: recording => root.screenCaptureRequested(recording)
                onDisplayOsdRequested: root.displayOsdRequested()
                onDisplaySettingsRequested: root.settingsRequested("display")
                onHotspotConfigRequested: {
                    detail.openHotspotEditor()
                    root.showDetail("network", wifiTile)
                }
                onQuickAppPickerRequested: anchor => root.showDetail("addApp", anchor)
                onQuickAppLaunchRequested: desktopId => root.quickAppLaunchRequested(desktopId)
                onQuickAppContextRequested: function(desktopId, title, anchor, position, focusReason) {
                    root.quickAppContextRequested(desktopId, title, anchor, position, focusReason)
                }
                onConfigureRequested: root.panelSettingsRequested()
            }
            Item {
                id: storageDrawerSlot
                objectName: "controlCenterStorageDrawerSlot"
                Layout.fillWidth: true
                readonly property real topOffset:
                    (connectivityGrid.visible ? connectivityGrid.implicitHeight + body.spacing : 0)
                    + (tiles.visible ? tiles.implicitHeight + body.spacing : 0)
                readonly property real targetHeight: Math.max(Kirigami.Units.gridUnit * 10,
                    flick.height - topOffset)
                Layout.preferredHeight: Math.max(0, Math.round(targetHeight * root.storageDrawerProgress))
                visible: root.storageDrawerProgress > 0.001
                opacity: Math.max(0, Math.min(1, root.storageDrawerProgress * 2.2))
                clip: true

                PunchiTopBarStorageDrawer {
                    id: storageDrawer
                    width: parent.width
                    height: parent.height
                    control: root.controls ? root.controls.storage : null
                    enabled: root.storageDrawerOpen && root.detailSection.length === 0
                    onCloseRequested: root.closeStorageDrawer()
                    onSettingsRequested: root.settingsRequested("storage")
                }
            }
            ColumnLayout {
                id: lowerControlsColumn
                objectName: "controlCenterLowerControls"
                Layout.fillWidth: true
                spacing: body.spacing
                opacity: Math.max(0, Math.min(1, 1 - root.storageDrawerProgress * 2.2))
                visible: opacity > 0.01
                enabled: !root.storageDrawerOpen && root.detailSection.length === 0

                PunchiTopBarSection {
                    id: themeSection
                    objectName: "topBarThemeSection"
                    visible: !!(root.controls && root.controls.themeMode && root.controls.themeMode.available)
                    Layout.fillWidth: true
                    PunchiTopBarThemeControl {
                        Layout.fillWidth: true
                        control: root.controls ? root.controls.themeMode : null
                        onSettingsRequested: root.settingsRequested("theme")
                    }
                }
                PunchiTopBarSection {
                    objectName: "topBarBrightnessSection"
                    visible: root.sectionVisible("brightness", true)
                    id: brightnessSection
                    Layout.fillWidth: true
                    PunchiTopBarBrightnessControl {
                        id: brightness
                        Layout.fillWidth: true
                        control: root.controls ? root.controls.brightness : null
                    }
                }
                PunchiTopBarSection {
                    objectName: "topBarVolumeSection"
                    visible: root.sectionVisible("volume", true)
                    id: volumeSection
                    Layout.fillWidth: true
                    PunchiTopBarVolumeControl {
                        id: volume
                        Layout.fillWidth: true
                        control: root.controls ? root.controls.audio : null
                        onSettingsRequested: root.settingsRequested("audio")
                    }
                }
                PunchiTopBarSection {
                    id: notificationsSection
                    objectName: "controlCenterNotificationsSection"
                    visible: root.split
                    Layout.fillWidth: true
                    PunchiNotificationHistoryContent {
                        id: controlCenterNotifications
                        Layout.fillWidth: true
                        showSettingsButton: true
                        fallbackEnabled: root.notificationsEnabled
                        fallbackRequested: root.notificationsRequested
                        entries: root.notificationsEnabled ? root.notificationEntries : []
                        unreadCount: root.notificationUnreadCount
                        active: root.split && root.notificationsActive
                        reducedMotion: root.reducedMotion
                        maxListHeight: flick.notificationsMaxListHeight
                        onSettingsRequested: root.settingsRequested("notifications")
                        onEnableFallbackRequested: root.enableNotificationFallbackRequested()
                        onRemoveRequested: id => root.notificationRemoveRequested(id)
                        onClearAllRequested: root.notificationClearAllRequested()
                        onActivateRequested: (id, desktopEntry, invokeDefault, isLive, appName, appIcon, appIconIsFile) => {
                            root.notificationActivateRequested(
                                id, desktopEntry, invokeDefault, isLive, appName, appIcon, appIconIsFile)
                        }
                    }
                }
                Button {
                    id: settingsButton
                    objectName: "controlCenterPanelSettings"
                    PunchiPointerCursor {}
                    visible: PunchiControlCenterItems.ids.every(
                        id => !root.sectionVisible(id, true))
                    text: qsTr("Dock settings")
                    onClicked: root.panelSettingsRequested()
                }
            }
        }
        Rectangle {
            objectName: "topBarDetailSurface"
            parent: flick
            visible: root.detailProgress > 0
            x: root.detailOrigin.x * (1 - root.detailProgress)
            y: root.detailOrigin.y * (1 - root.detailProgress)
            width: root.detailOrigin.width + (flick.width - root.detailOrigin.width) * root.detailProgress
            height: root.detailOrigin.height + (flick.height - root.detailOrigin.height) * root.detailProgress
            radius: Kirigami.Units.cornerRadius
            color: Kirigami.Theme.backgroundColor
        }
        PunchiTopBarConnectivityDetail {
            id: detail
            parent: flick
            anchors.fill: parent
            visible: (root.detailSection === "network" || root.detailSection === "bluetooth")
                && root.detailProgress > 0.5
            opacity: Math.max(0, (root.detailProgress - 0.5) * 2)
            enabled: root.detailOpen
                && (root.detailSection === "network" || root.detailSection === "bluetooth")
                && root.detailProgress === 1
            bluetooth: root.detailSection === "bluetooth"
            control: root.controls ? (detail.bluetooth ? root.controls.bluetooth : root.controls.network) : null
            reducedMotion: root.reducedMotion
            onBackRequested: root.closeDetail()
            onSettingsRequested: root.settingsRequested(detail.bluetooth ? "bluetooth" : "network")
            onBluetoothPairingRequested: root.bluetoothPairingRequested()
        }
        PunchiTopBarQuickAppPicker {
            id: quickAppPicker
            parent: flick
            anchors.fill: parent
            visible: root.detailSection === "addApp" && root.detailProgress > 0.5
            opacity: Math.max(0, (root.detailProgress - 0.5) * 2)
            enabled: root.detailOpen && root.detailSection === "addApp" && root.detailProgress === 1
            applicationSearch: root.controls ? root.controls.applicationSearch : null
            pinnedApps: root.pinnedApps
            maximumQuickApps: PunchiControlCenterItems.maximumQuickApps
            onBackRequested: root.closeDetail()
            onAppSelected: desktopId => {
                root.quickAppPinRequested(desktopId)
                root.closeDetail()
            }
        }
    }
    Flickable {
        id: secondary
        objectName: "controlCenterSecondary"
        visible: false
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.alignment: Qt.AlignTop
        Layout.preferredHeight: implicitHeight
        implicitHeight: 0
        contentWidth: width
        contentHeight: 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: PunchiVerticalScrollBar {
            id: secondaryScrollBar
            objectName: "controlCenterSecondaryScrollBar"
        }
        ColumnLayout {
            id: secondaryBody
            width: Math.max(0, secondary.width - secondaryScrollBar.clearance)
        }
    }
    PunchiTopBarContextColumn {
        omittedEntries: root.omittedEntries
        reducedMotion: root.reducedMotion
        id: context
        visible: !root.split
        parent: lowerControlsColumn
        Layout.preferredWidth: body.width
        Layout.fillWidth: true
        controls: root.controls
        itemModes: root.itemModes
        showAll: root.showAll
        onSettingsRequested: function(module) { root.settingsRequested(module) }
    }

}
