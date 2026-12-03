// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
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
    property bool utilitiesOpen: false
    onUtilitiesOpenChanged: flick.contentY = 0
    onSplitChanged: {
        if (root.split) root.utilitiesOpen = false
        if (root.visible && root.Window.active) Qt.callLater(root.focusFirst)
    }
    onLayoutChanged: {
        root.utilitiesOpen = false
        if (root.visible && root.Window.active) Qt.callLater(root.focusFirst)
    }
    property var controls: null
    property var itemModes: ({})
    property bool showAll: false
    signal panelSettingsRequested()
    function sectionVisible(id: string, relevant: bool): bool {
        return PunchiControlCenterItems.visible(root.itemModes, root.showAll, id, relevant)
    }
    function sectionForced(id: string): bool {
        return PunchiControlCenterItems.forced(root.itemModes, root.showAll, id)
    }
    function reconcileVisibility(): void {
        if (root.detailOpen && !root.sectionVisible(
                root.detailSection === "network" ? "wifi" : "bluetooth", true))
            root.resetDetail()
        if (root.visible && root.Window.active) root.focusFirst()
    }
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
    Keys.onEscapePressed: event => {
        if (root.detailOpen) root.closeDetail()
        else if (root.utilitiesOpen) {
            root.utilitiesOpen = false
            Qt.callLater(function() { utilitiesButton.forceActiveFocus(Qt.PopupFocusReason) })
        }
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
        const origin = tile.mapToItem(flick, 0, 0)
        root.detailOrigin = Qt.rect(origin.x, origin.y, tile.width, tile.height)
        root.forceActiveFocus(Qt.PopupFocusReason)
        root.detailSection = section
        root.detailOpen = true
        root.setNetworkScanning(section === "network")
    }
    function resetDetail(): void {
        root.setNetworkScanning(false)
        root.utilitiesOpen = false
        root.resettingDetail = true
        root.detailSection = ""
        root.detailOpen = false
        root.resettingDetail = false
    }
    function closeDetail(): void {
        root.setNetworkScanning(false)
        root.detailOpen = false
        root.restoreDetailFocus()
    }
    // Quickshell only exposes known networks while the scanner is off. Keep it
    // running exactly while the Wi-Fi detail is open, including a device that
    // appears after the detail was opened.
    function setNetworkScanning(enabled: bool): void {
        if (!root.controls || !root.controls.network) return
        root.controls.network.setScanning(enabled)
    }
    function restoreDetailFocus(): void {
        if (root.detailOpen || root.detailProgress !== 0 || root.detailSection.length === 0) return
        const wasBluetooth = root.detailSection === "bluetooth"
        root.detailSection = ""
        if (wasBluetooth && root.sectionVisible("bluetooth", true)) bluetooth.focusDetails()
        else if (!wasBluetooth && root.sectionVisible("wifi", true)) wifi.focusDetails()
        else root.focusFirst()
    }
    onDetailProgressChanged: {
        if (root.detailOpen && root.detailProgress === 1) detail.focusFirst()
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
        context.resetTransientResults()
    }
    function focusFirst(): void {
        if (root.utilitiesOpen) utilitiesBack.forceActiveFocus(Qt.PopupFocusReason)
        else if (root.detailOpen) detail.focusFirst()
        else if (wifiTile.visible && wifi.control && wifi.control.actionEnabled) wifi.focusFirst()
        else if (bluetoothTile.visible && bluetooth.control && bluetooth.control.actionEnabled) bluetooth.focusFirst()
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
        Layout.maximumWidth: root.split ? root.primaryWidth : Number.POSITIVE_INFINITY
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignTop
        Layout.preferredHeight: implicitHeight
        implicitHeight: root.fillHeight ? root.maximumHeight
            : Math.min(root.utilitiesOpen ? utilitiesPage.implicitHeight : body.implicitHeight, root.maximumHeight)
        contentWidth: width
        contentHeight: root.utilitiesOpen ? utilitiesPage.implicitHeight : body.implicitHeight
        clip: true
        interactive: !root.detailOpen && contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout {
            id: body
            objectName: "topBarControlsBody"
            width: flick.width
            opacity: 1 - root.detailProgress
            visible: !root.utilitiesOpen && root.detailProgress < 1
            enabled: root.detailSection.length === 0
            spacing: Kirigami.Units.smallSpacing
            Button {
                id: utilitiesButton
                objectName: "controlCenterOpenUtilities"
                visible: !root.split
                text: qsTr("Utilities")
                onClicked: {
                    root.resetDetail()
                    root.utilitiesOpen = true
                    Qt.callLater(root.focusFirst)
                }
            }
            GridLayout {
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
            PunchiTopBarSection {
                objectName: "topBarDndSection"
                visible: root.sectionVisible("dnd", true)
                id: dndSection
                Layout.fillWidth: true
                PunchiTopBarDoNotDisturbControl {
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.dnd : null
                    onSettingsRequested: root.settingsRequested("notifications")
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
            Button {
                id: settingsButton
                objectName: "controlCenterPanelSettings"
                visible: PunchiControlCenterItems.ids.every(
                    id => !root.sectionVisible(id, true))
                text: qsTr("Dock settings")
                onClicked: root.panelSettingsRequested()
            }
        }
        ColumnLayout {
            id: utilitiesPage
            width: flick.width
            visible: root.utilitiesOpen
            Button {
                id: utilitiesBack
                objectName: "controlCenterUtilitiesBack"
                text: qsTr("Back")
                onClicked: {
                    root.utilitiesOpen = false
                    Qt.callLater(function() { utilitiesButton.forceActiveFocus(Qt.PopupFocusReason) })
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
            visible: root.detailProgress > 0.5
            opacity: Math.max(0, (root.detailProgress - 0.5) * 2)
            enabled: root.detailOpen && root.detailProgress === 1
            bluetooth: root.detailSection === "bluetooth"
            control: root.controls ? (detail.bluetooth ? root.controls.bluetooth : root.controls.network) : null
            onBackRequested: root.closeDetail()
            onSettingsRequested: root.settingsRequested(detail.bluetooth ? "bluetooth" : "network")
        }
    }
    Flickable {
        id: secondary
        objectName: "controlCenterSecondary"
        visible: root.split
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.alignment: Qt.AlignTop
        Layout.preferredHeight: implicitHeight
        implicitHeight: root.fillHeight ? root.maximumHeight
            : Math.min(context.implicitHeight, root.maximumHeight)
        contentWidth: width
        contentHeight: context.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        ColumnLayout { id: secondaryBody; width: secondary.width }
    }
    PunchiTopBarContextColumn {
        id: context
        parent: root.split ? secondaryBody
            : root.utilitiesOpen || root.layout === "split" ? utilitiesPage : body
        Layout.preferredWidth: root.split ? secondary.width : flick.width
        Layout.fillWidth: true
        controls: root.controls
        itemModes: root.itemModes
        showAll: root.showAll
        showUtilities: root.split || root.utilitiesOpen
        onSettingsRequested: function(module) { root.settingsRequested(module) }
    }

}
