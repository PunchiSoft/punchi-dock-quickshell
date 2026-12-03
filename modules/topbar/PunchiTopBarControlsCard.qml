// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiMotion.js" as PunchiMotion

// Compact quick-controls card: connectivity and Do Not Disturb first, then
// brightness and volume bands, then media and removable storage only when their
// providers have content. Each group keeps the KDE settings access beside the
// control it configures; the card scrolls instead of growing past the screen.
ColumnLayout {
    id: root
    property var controls: null
    property real maximumHeight: Kirigami.Units.gridUnit * 24
    // The selected size profile: Small always stacks Wi-Fi and Bluetooth;
    // Full height fills the available card area even with little content.
    property bool singleColumn: false
    property bool fillHeight: false
    property bool reducedMotion: false
    signal settingsRequested(string module)
    signal bluetoothPairingRequested()
    objectName: "topBarControlsCard"
    spacing: Kirigami.Units.smallSpacing
    implicitHeight: flick.implicitHeight
    readonly property int connectivityColumns: root.singleColumn ? 1
        : root.width >= Kirigami.Units.gridUnit * 9 * 2 + Kirigami.Units.smallSpacing ? 2 : 1
    property string detailSection: ""
    property bool detailOpen: false
    property bool resettingDetail: false
    property rect detailOrigin
    property real detailProgress: root.detailOpen ? 1 : 0
    Keys.onEscapePressed: event => {
        if (root.detailOpen) root.closeDetail()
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
        if (wasBluetooth) bluetooth.focusDetails()
        else wifi.focusDetails()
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
        if (storage) storage.clearTransientResult()
    }
    function focusFirst(): void {
        if (root.detailOpen) detail.focusFirst()
        else if (wifi.control && wifi.control.actionEnabled) wifi.focusFirst()
        else if (brightness.ready) brightness.focusFirst()
        else if (volume) volume.focusFirst()
    }
    Flickable {
        id: flick
        objectName: "topBarControlsFlickable"
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        implicitHeight: root.fillHeight ? root.maximumHeight
            : Math.min(body.implicitHeight, root.maximumHeight)
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        interactive: !root.detailOpen && contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: body
            objectName: "topBarControlsBody"
            width: flick.width
            opacity: 1 - root.detailProgress
            visible: root.detailProgress < 1
            enabled: root.detailSection.length === 0
            spacing: Kirigami.Units.smallSpacing
            GridLayout {
                objectName: "topBarConnectivitySection"
                Layout.fillWidth: true
                columns: root.connectivityColumns
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                PunchiTopBarSection {
                    id: wifiTile
                    objectName: "topBarWifiSection"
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
                Layout.fillWidth: true
                PunchiTopBarDoNotDisturbControl {
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.dnd : null
                    onSettingsRequested: root.settingsRequested("notifications")
                }
            }
            PunchiTopBarSection {
                objectName: "topBarBrightnessSection"
                Layout.fillWidth: true
                PunchiTopBarBrightnessControl {
                    id: brightness
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.brightness : null
                }
            }
            PunchiTopBarSection {
                objectName: "topBarVolumeSection"
                Layout.fillWidth: true
                PunchiTopBarVolumeControl {
                    id: volume
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.audio : null
                    onSettingsRequested: root.settingsRequested("audio")
                }
            }
            PunchiTopBarSection {
                objectName: "topBarMediaSection"
                Layout.fillWidth: true
                visible: root.controls !== null && root.controls.media !== null
                    && root.controls.media.available === true
                PunchiTopBarMediaControl {
                    id: media
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.media : null
                }
            }
            PunchiTopBarSection {
                objectName: "topBarStorageSection"
                Layout.fillWidth: true
                visible: root.controls !== null && root.controls.storage !== null
                    && (root.controls.storage.devices.length > 0
                        || root.controls.storage.lastOperation.length > 0)
                PunchiTopBarStorageControl {
                    id: storage
                    Layout.fillWidth: true
                    control: root.controls ? root.controls.storage : null
                    onSettingsRequested: root.settingsRequested("storage")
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
}
