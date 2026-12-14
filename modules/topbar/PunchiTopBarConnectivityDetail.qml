// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

FocusScope {
    id: root
    objectName: "topBarConnectivityDetail"
    property bool pointerEmphasis: true
    // The expanding surface is a sibling that grows over the card. Keep the
    // detail content above it; equal z let the surface paint over the rows.
    z: 1
    required property bool bluetooth
    property var control: null
    property bool reducedMotion: false
    property bool searchExpanded: false
    property string searchQuery: ""
    property var passphraseTarget: null
    property var bluetoothTarget: null
    property bool hotspotExpanded: false
    property bool hotspotPassphraseVisible: false
    readonly property string trimmedSearch: root.searchQuery.trim().toLowerCase()
    readonly property bool wifiAvailable: !root.bluetooth && root.control !== null
        && root.control.available === true
    readonly property bool wifiHardwareOn: root.wifiAvailable
        && root.control.hardwareEnabled === true
    readonly property bool wifiDevicePresent: root.wifiAvailable
        && root.control.devicePresent === true
    readonly property bool wifiEnabled: root.wifiAvailable
        && root.wifiHardwareOn && root.control.enabled === true
    readonly property bool wifiListEligible: root.wifiEnabled && root.wifiDevicePresent
    readonly property bool bluetoothAvailable: root.bluetooth && root.control !== null
        && root.control.available === true
    readonly property bool bluetoothEligible: root.bluetoothAvailable
        && root.control.powered === true && root.control.blocked !== true
    readonly property bool listSearchEligible: root.bluetooth ? root.bluetoothEligible : root.wifiListEligible
    readonly property var connectedNetwork: root.wifiEnabled && root.control
        ? root.control.connectedNetwork : null
    readonly property var filteredAvailableNetworks: {
        if (root.bluetooth || !root.wifiListEligible || !root.control) return []
        const source = root.control.availableNetworks || []
        if (root.trimmedSearch.length === 0) return source
        const query = root.trimmedSearch
        const filtered = []
        for (const network of source) {
            if (!network) continue
            const name = String(network.name || "").toLowerCase()
            if (name.indexOf(query) !== -1) filtered.push(network)
        }
        return filtered
    }
    readonly property var filteredBluetoothDevices: {
        if (!root.bluetooth || !root.bluetoothEligible || !root.control) return []
        const source = root.control.devices || []
        if (root.trimmedSearch.length === 0) return source
        const query = root.trimmedSearch
        const filtered = []
        for (const dev of source) {
            if (!dev) continue
            const name = String(dev.name || dev.address || "").toLowerCase()
            if (name.indexOf(query) !== -1) filtered.push(dev)
        }
        return filtered
    }
    readonly property int availableTotalCount: !root.bluetooth && root.wifiListEligible
        && root.control && root.control.availableNetworks
        ? root.control.availableNetworks.length : 0

    signal backRequested()
    signal settingsRequested()
    signal bluetoothPairingRequested()

    function focusFirst(): void { backButton.forceActiveFocus(Qt.PopupFocusReason) }
    function openSearch(): void {
        if (!root.listSearchEligible) return
        root.searchExpanded = true
        Qt.callLater(() => searchField.forceActiveFocus(Qt.TabFocusReason))
    }
    function dismissSearch(restoreFocus: bool): void {
        const hadSearch = root.searchExpanded || root.searchQuery.length > 0
        if (searchField.text.length > 0) searchField.text = ""
        root.searchQuery = ""
        root.searchExpanded = false
        if (restoreFocus && hadSearch && searchButton.visible && searchButton.enabled)
            searchButton.forceActiveFocus(Qt.BacktabFocusReason)
    }
    function syncWifiChecked(): void {
        if (!root.bluetooth && root.control && typeof root.control.setEnabled === "function")
            wifiSwitch.checked = root.control.enabled === true
    }
    function syncBluetoothChecked(): void {
        if (root.bluetooth && root.control && typeof root.control.setPowered === "function")
            bluetoothSwitch.checked = root.control.powered === true
    }
    function openHotspotEditor(): void {
        if (root.bluetooth) return
        root.passphraseTarget = null
        root.dismissSearch(false)
        if (hotspotSsidField.text.length === 0)
            hotspotSsidField.text = root.control && root.control.hotspotSsid
                ? root.control.hotspotSsid : qsTr("PunchiHotspot")
        root.hotspotExpanded = true
        Qt.callLater(() => hotspotSsidField.forceActiveFocus(Qt.TabFocusReason))
    }

    onVisibleChanged: {
        if (!root.visible) {
            root.passphraseTarget = null
            root.bluetoothTarget = null
            root.hotspotExpanded = false
            root.hotspotPassphraseVisible = false
            if (hotspotPassphraseField.text.length > 0) hotspotPassphraseField.text = ""
            root.dismissSearch(false)
            if (root.bluetooth && root.control && root.control.discovering === true
                    && typeof root.control.setDiscovering === "function")
                root.control.setDiscovering(false)
            if (!root.bluetooth && root.control && typeof root.control.clearConnectError === "function")
                root.control.clearConnectError()
            if (!root.bluetooth && root.control && typeof root.control.clearHotspotError === "function")
                root.control.clearHotspotError()
            if (root.bluetooth && root.control && typeof root.control.clearDeviceError === "function")
                root.control.clearDeviceError()
        }
    }
    onBluetoothChanged: {
        root.passphraseTarget = null
        root.bluetoothTarget = null
        root.dismissSearch(false)
        root.syncWifiChecked()
        root.syncBluetoothChecked()
    }
    onWifiListEligibleChanged: {
        if (!root.wifiListEligible) {
            root.passphraseTarget = null
            root.dismissSearch(false)
        }
    }
    onBluetoothEligibleChanged: {
        if (!root.bluetoothEligible) {
            root.bluetoothTarget = null
            if (root.bluetooth) root.dismissSearch(false)
        }
    }
    onFilteredAvailableNetworksChanged: {
        if (root.passphraseTarget !== null
                && root.filteredAvailableNetworks.indexOf(root.passphraseTarget) === -1)
            root.passphraseTarget = null
    }
    onFilteredBluetoothDevicesChanged: {
        if (root.bluetoothTarget !== null
                && root.filteredBluetoothDevices.indexOf(root.bluetoothTarget) === -1)
            root.bluetoothTarget = null
    }
    onControlChanged: {
        root.syncWifiChecked()
        root.syncBluetoothChecked()
    }
    Component.onCompleted: {
        root.syncWifiChecked()
        root.syncBluetoothChecked()
    }
    Keys.onEscapePressed: event => {
        if (!root.bluetooth && root.passphraseTarget !== null) {
            root.passphraseTarget = null
            event.accepted = true
        } else if (root.bluetooth && root.bluetoothTarget !== null) {
            root.bluetoothTarget = null
            event.accepted = true
        } else if (root.searchExpanded) {
            root.dismissSearch(true)
            event.accepted = true
        } else {
            root.backRequested()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2
            ToolButton {
                id: backButton
                objectName: "topBarConnectivityBack"
                PunchiPointerCursor {}
                icon.name: "go-previous-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Back to quick controls")
                onClicked: root.backRequested()
            }
            Label {
                Layout.fillWidth: true
                text: root.bluetooth ? qsTr("Bluetooth") : qsTr("Networks")
                font.bold: true
                elide: Text.ElideRight
            }
            ToolButton {
                id: searchButton
                objectName: "topBarWifiSearchButton"
                PunchiPointerCursor {}
                visible: true
                enabled: root.listSearchEligible
                checkable: true
                checked: root.searchExpanded
                icon.name: "system-search-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: root.bluetooth ? qsTr("Search Bluetooth devices") : qsTr("Search networks")
                onClicked: {
                    if (root.searchExpanded) root.dismissSearch(true)
                    else root.openSearch()
                }
            }
            ToolButton {
                id: scanButton
                objectName: "topBarWifiScanButton"
                PunchiPointerCursor {}
                visible: (!root.bluetooth && root.control !== null && root.control.scannerSupported === true)
                    || (root.bluetooth && root.control !== null && root.control.discoverySupported === true)
                enabled: root.listSearchEligible
                checkable: root.bluetooth
                checked: root.bluetooth && root.control !== null && root.control.discovering === true
                icon.name: "view-refresh-symbolic"
                icon.color: checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                Accessible.name: root.bluetooth ? qsTr("Scan for Bluetooth devices") : qsTr("Scan for networks")
                PunchiBalloonTooltip {
                    objectName: "connectivityScanTooltip"
                    targetItem: scanButton
                    preferredEdge: "bottom"
                    text: root.bluetooth
                        ? (scanButton.checked ? qsTr("Stop scanning") : qsTr("Scan for devices"))
                        : qsTr("Refresh networks")
                    visible: scanButton.hovered
                }
                onClicked: {
                    if (!root.control) return
                    if (root.bluetooth && typeof root.control.setDiscovering === "function")
                        root.control.setDiscovering(root.control.discovering !== true)
                    else if (!root.bluetooth && typeof root.control.refreshScan === "function")
                        root.control.refreshScan()
                }
            }
            ToolButton {
                id: btPairWizardButton
                objectName: "topBarBluetoothPairWizard"
                PunchiPointerCursor {}
                visible: root.bluetooth && root.bluetoothAvailable
                icon.name: "list-add-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Pair new device")
                PunchiBalloonTooltip {
                    objectName: "bluetoothPairTooltip"
                    targetItem: btPairWizardButton
                    preferredEdge: "bottom"
                    text: qsTr("Pair new device…")
                    visible: btPairWizardButton.hovered
                }
                onClicked: root.bluetoothPairingRequested()
            }
            ToolButton {
                id: settingsButton
                objectName: "topBarConnectivitySettings"
                PunchiPointerCursor {}
                icon.name: "settings-configure"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: root.bluetooth ? qsTr("Bluetooth settings") : qsTr("Network settings")
                onClicked: root.settingsRequested()
            }
        }

        // Wi-Fi radio row reflects confirmed adapter state and separates toggle control from search/scan.
        RowLayout {
            id: wifiRadioRow
            objectName: "topBarWifiRadioRow"
            visible: !root.bluetooth
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: root.control ? root.control.iconName : "network-wireless-off"
                color: root.wifiListEligible ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    text: qsTr("Wi-Fi")
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Label {
                    objectName: "topBarWifiStatus"
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    text: {
                        if (!root.wifiAvailable) return qsTr("Unavailable")
                        if (!root.wifiHardwareOn) return qsTr("Radio blocked")
                        if (!root.wifiDevicePresent) return qsTr("No Wi-Fi adapter")
                        if (root.control.pending) return qsTr("Applying…")
                        if (root.control.errorCode.length > 0) return qsTr("Not confirmed")
                        if (!root.wifiEnabled) return qsTr("Off")
                        if (root.control.scanning) return qsTr("Scanning…")
                        return root.control.connected ? qsTr("Connected") : qsTr("On")
                    }
                }
            }
            Switch {
                id: wifiSwitch
                objectName: "topBarConnectivityWifiSwitch"
                PunchiPointerCursor {}
                Accessible.name: qsTr("Wi-Fi")
                enabled: root.control !== null && root.control.actionEnabled === true
                onCheckedChanged: {
                    if (!root.bluetooth && root.control
                            && typeof root.control.setEnabled === "function"
                            && checked !== root.control.enabled)
                        root.control.setEnabled(checked)
                }
                readonly property Connections stateChanges: Connections {
                    target: !root.bluetooth ? root.control : null
                    ignoreUnknownSignals: true
                    function onEnabledChanged() { if (!wifiSwitch.pressed) root.syncWifiChecked() }
                    function onPendingChanged() { if (!root.control.pending) root.syncWifiChecked() }
                    function onErrorCodeChanged() { root.syncWifiChecked() }
                    function onHotspotActiveChanged() {
                        if (root.control.hotspotActive === true) {
                            root.hotspotExpanded = false
                            root.hotspotPassphraseVisible = false
                            if (hotspotPassphraseField.text.length > 0) hotspotPassphraseField.text = ""
                        }
                    }
                }
            }
        }

        // Wi-Fi Hotspot (AP mode) card with saved quick toggle and inline SSID/passphrase setup.
        PunchiTopBarSection {
            id: hotspotSection
            objectName: "topBarHotspotSection"
            visible: !root.bluetooth && root.control !== null && root.control.hotspotSupported === true
            Layout.fillWidth: true
            padding: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: "network-wireless-hotspot-symbolic"
                    color: root.control && root.control.hotspotActive
                        ? Kirigami.Theme.highlightColor
                        : (root.wifiEnabled ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        text: qsTr("Wi-Fi Hotspot")
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Label {
                        objectName: "topBarHotspotStatus"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: root.control && root.control.hotspotError && root.control.hotspotError.length > 0
                            ? Kirigami.Theme.negativeTextColor
                            : Kirigami.Theme.disabledTextColor
                        text: {
                            if (!root.control) return qsTr("Unavailable")
                            if (root.control.hotspotBusy) return qsTr("Applying…")
                            if (root.control.hotspotError === "auth") return qsTr("Invalid passphrase or permission denied")
                            if (root.control.hotspotError.length > 0) return qsTr("Could not update hotspot")
                            if (!root.wifiEnabled) return qsTr("Turn Wi-Fi on to use hotspot")
                            if (root.control.hotspotActive) return qsTr("Active · %1").arg(root.control.hotspotSsid)
                            return root.control.hotspotHasSavedConnection
                                ? qsTr("Ready · %1").arg(root.control.hotspotSsid)
                                : qsTr("Configure SSID and passphrase")
                        }
                    }
                }

                ToolButton {
                    id: hotspotConfigureButton
                    objectName: "topBarHotspotConfigure"
                    PunchiPointerCursor {}
                    icon.name: "settings-configure"
                    icon.color: Kirigami.Theme.textColor
                    Accessible.name: qsTr("Configure Wi-Fi Hotspot")
                    PunchiBalloonTooltip {
                        targetItem: hotspotConfigureButton
                        text: root.hotspotExpanded ? qsTr("Hide hotspot settings") : qsTr("Configure hotspot")
                        visible: hotspotConfigureButton.hovered
                    }
                    onClicked: {
                        if (root.hotspotExpanded) {
                            root.hotspotExpanded = false
                            root.hotspotPassphraseVisible = false
                            if (hotspotPassphraseField.text.length > 0) hotspotPassphraseField.text = ""
                        } else {
                            root.openHotspotEditor()
                        }
                    }
                }

                Switch {
                    id: hotspotSwitch
                    objectName: "topBarHotspotSwitch"
                    PunchiPointerCursor {}
                    Accessible.name: qsTr("Wi-Fi Hotspot")
                    checked: !root.bluetooth && root.control ? root.control.hotspotActive === true : false
                    enabled: !root.bluetooth && root.control !== null
                        && root.control.hotspotActionEnabled === true
                        && (root.control.hotspotActive === true || root.control.hotspotHasSavedConnection === true)
                    onToggled: {
                        if (!root.bluetooth && root.control && typeof root.control.toggleHotspot === "function")
                            root.control.toggleHotspot()
                    }
                }
            }

            ColumnLayout {
                id: hotspotEditorDrawer
                objectName: "topBarHotspotEditor"
                visible: root.hotspotExpanded
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing * 0.75

                Label {
                    visible: root.control !== null && root.control.connected === true
                        && root.control.hotspotActive !== true
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.neutralTextColor
                    text: qsTr("Starting a hotspot on a single Wi-Fi adapter disconnects the active network.")
                    textFormat: Text.PlainText
                }

                TextField {
                    id: hotspotSsidField
                    objectName: "topBarHotspotSsidField"
                    Layout.fillWidth: true
                    maximumLength: 32
                    placeholderText: qsTr("Hotspot name (SSID)")
                    Accessible.name: qsTr("Hotspot name")
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing / 2

                    TextField {
                        id: hotspotPassphraseField
                        objectName: "topBarHotspotPassphraseField"
                        Layout.fillWidth: true
                        maximumLength: 64
                        echoMode: root.hotspotPassphraseVisible ? TextInput.Normal : TextInput.Password
                        placeholderText: qsTr("Passphrase (8–63 characters)")
                        Accessible.name: qsTr("Hotspot passphrase")
                    }

                    ToolButton {
                        objectName: "topBarHotspotPassphraseToggle"
                        PunchiPointerCursor {}
                        icon.name: root.hotspotPassphraseVisible ? "view-hidden" : "view-visible"
                        icon.color: Kirigami.Theme.textColor
                        Accessible.name: root.hotspotPassphraseVisible
                            ? qsTr("Hide passphrase") : qsTr("Show passphrase")
                        onClicked: root.hotspotPassphraseVisible = !root.hotspotPassphraseVisible
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Item { Layout.fillWidth: true }

                    Button {
                        objectName: "topBarHotspotCancel"
                        PunchiPointerCursor {}
                        text: qsTr("Cancel")
                        onClicked: {
                            root.hotspotExpanded = false
                            root.hotspotPassphraseVisible = false
                            if (hotspotPassphraseField.text.length > 0) hotspotPassphraseField.text = ""
                        }
                    }

                    Button {
                        objectName: "topBarHotspotStartButton"
                        PunchiPointerCursor {}
                        text: root.control && root.control.hotspotActive ? qsTr("Restart") : qsTr("Start Hotspot")
                        enabled: root.control !== null && root.control.hotspotActionEnabled === true
                            && hotspotSsidField.text.trim().length > 0
                            && hotspotPassphraseField.text.length >= 8
                            && hotspotPassphraseField.text.length <= 63
                        onClicked: {
                            if (root.control && typeof root.control.startHotspot === "function")
                                root.control.startHotspot(hotspotSsidField.text.trim(), hotspotPassphraseField.text)
                        }
                    }
                }
            }
        }

        // Bluetooth adapter card mirrors Wi-Fi radio control.
        RowLayout {
            id: bluetoothRadioRow
            objectName: "topBarBluetoothRadioRow"
            visible: root.bluetooth
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: root.control && root.control.iconName ? root.control.iconName : "network-bluetooth-inactive"
                color: root.bluetoothEligible ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Layout.alignment: Qt.AlignVCenter
                Accessible.ignored: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    text: qsTr("Bluetooth")
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Label {
                    objectName: "topBarBluetoothStatus"
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                    text: root.control ? root.control.statusText : qsTr("Unavailable")
                }
            }
            Switch {
                id: bluetoothSwitch
                objectName: "topBarConnectivityBluetoothSwitch"
                PunchiPointerCursor {}
                Accessible.name: qsTr("Bluetooth")
                enabled: root.control !== null && root.control.actionEnabled === true
                onCheckedChanged: {
                    if (root.bluetooth && root.control
                            && typeof root.control.setPowered === "function"
                            && checked !== root.control.powered)
                        root.control.setPowered(checked)
                }
                readonly property Connections btStateChanges: Connections {
                    target: root.bluetooth ? root.control : null
                    ignoreUnknownSignals: true
                    function onPoweredChanged() { if (!bluetoothSwitch.pressed) root.syncBluetoothChecked() }
                    function onPendingChanged() { if (!root.control.pending) root.syncBluetoothChecked() }
                    function onErrorCodeChanged() { root.syncBluetoothChecked() }
                }
            }
        }

        RowLayout {
            id: searchRow
            objectName: "topBarWifiSearchRow"
            visible: root.searchExpanded && root.listSearchEligible
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2
            TextField {
                id: searchField
                objectName: "topBarWifiSearchField"
                Layout.fillWidth: true
                placeholderText: root.bluetooth ? qsTr("Search devices…") : qsTr("Search networks…")
                Accessible.name: root.bluetooth ? qsTr("Search Bluetooth devices") : qsTr("Search Wi-Fi networks")
                onTextChanged: root.searchQuery = text
                Keys.onEscapePressed: event => {
                    root.dismissSearch(true)
                    event.accepted = true
                }
            }
            ToolButton {
                objectName: "topBarWifiSearchClear"
                PunchiPointerCursor {}
                visible: searchField.text.length > 0
                icon.name: "edit-clear-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Clear search")
                onClicked: {
                    searchField.clear()
                    searchField.forceActiveFocus(Qt.TabFocusReason)
                }
            }
        }

        // Active Wi-Fi connection card stays pinned and visible even while filtering Available.
        Rectangle {
            id: connectedCard
            objectName: "topBarWifiConnectedCard"
            visible: !root.bluetooth && root.connectedNetwork !== null
            Layout.fillWidth: true
            implicitHeight: connectedRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius * 1.5
            color: Kirigami.Theme.alternateBackgroundColor
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
            border.width: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 4))
            Accessible.role: Accessible.Grouping
            Accessible.name: {
                if (!root.connectedNetwork) return ""
                const name = String(root.connectedNetwork.name || "")
                const sec = root.control ? root.control.securityName(root.connectedNetwork) : ""
                return [name, qsTr("Connected"), sec].filter(part => part.length > 0).join(", ")
            }
            RowLayout {
                id: connectedRow
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.7
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                    Layout.alignment: Qt.AlignVCenter
                    Kirigami.Icon {
                        objectName: "topBarNetworkSignal"
                        anchors.centerIn: parent
                        source: root.connectedNetwork && root.control
                            ? root.control.signalIcon(root.connectedNetwork) : "network-wireless"
                        color: Kirigami.Theme.highlightColor
                        width: Kirigami.Units.iconSizes.smallMedium
                        height: Kirigami.Units.iconSizes.smallMedium
                        Accessible.ignored: true
                    }
                    Kirigami.Icon {
                        objectName: "topBarNetworkSecurity"
                        visible: root.connectedNetwork !== null && root.control !== null
                            && root.control.isSecure(root.connectedNetwork)
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        source: "object-locked"
                        color: Kirigami.Theme.textColor
                        width: Math.max(10, Math.round(Kirigami.Units.iconSizes.small * 0.65))
                        height: width
                        Accessible.ignored: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0
                    Label {
                        objectName: "topBarNetworkName"
                        Layout.fillWidth: true
                        text: root.connectedNetwork ? String(root.connectedNetwork.name || "") : ""
                        textFormat: Text.PlainText
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Label {
                        objectName: "topBarWifiConnectedSummary"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.positiveTextColor
                        text: {
                            if (!root.connectedNetwork || !root.control) return ""
                            const sec = root.control.securityName(root.connectedNetwork)
                            return sec.length > 0
                                ? qsTr("Connected · %1").arg(sec) : qsTr("Connected")
                        }
                    }
                }
                Button {
                    objectName: "topBarWifiDisconnect"
                    PunchiPointerCursor {}
                    visible: !!(root.control && root.control.disconnectSupported)
                    text: qsTr("Disconnect")
                    font: Kirigami.Theme.smallFont
                    padding: Kirigami.Units.smallSpacing
                    horizontalPadding: Kirigami.Units.smallSpacing * 1.5
                    Accessible.name: qsTr("Disconnect from %1").arg(
                        root.connectedNetwork ? String(root.connectedNetwork.name || "") : "")
                    onClicked: if (root.control && typeof root.control.disconnectNetwork === "function")
                        root.control.disconnectNetwork(root.connectedNetwork)
                }
            }
        }

        RowLayout {
            objectName: "topBarWifiConnectFeedback"
            visible: (!root.bluetooth && root.control !== null
                    && String(root.control.connectError || "").length > 0)
                || (root.bluetooth && root.control !== null
                    && String(root.control.deviceError || "").length > 0)
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            Label {
                objectName: "topBarWifiConnectFeedbackText"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.negativeTextColor
                text: {
                    if (!root.control) return ""
                    if (root.bluetooth) {
                        const devName = String(root.control.deviceErrorName || "")
                        if (root.control.deviceError === "timeout")
                            return devName.length > 0
                                ? qsTr("Bluetooth request timed out for %1").arg(devName)
                                : qsTr("Bluetooth request timed out")
                        return devName.length > 0
                            ? qsTr("Could not update Bluetooth device %1").arg(devName)
                            : qsTr("Bluetooth action unavailable")
                    }
                    const name = String(root.control.connectErrorName || "")
                    switch (root.control.connectError) {
                    case "timeout":
                        return name.length > 0
                            ? qsTr("Connection timed out for %1").arg(name)
                            : qsTr("Connection timed out")
                    case "disappeared":
                        return name.length > 0
                            ? qsTr("%1 is no longer available").arg(name)
                            : qsTr("Network is no longer available")
                    case "auth":
                        return name.length > 0
                            ? qsTr("Authentication required for %1").arg(name)
                            : qsTr("Authentication required")
                    case "unavailable":
                        return qsTr("Cannot switch network right now")
                    default:
                        return name.length > 0
                            ? qsTr("Could not connect to %1").arg(name)
                            : qsTr("Could not connect")
                    }
                }
            }
            ToolButton {
                objectName: "topBarWifiFeedbackSettings"
                PunchiPointerCursor {}
                icon.name: "settings-configure"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: root.bluetooth ? qsTr("Bluetooth settings") : qsTr("Network settings")
                onClicked: root.settingsRequested()
            }
        }

        RowLayout {
            objectName: "topBarWifiAvailableHeader"
            visible: (root.bluetooth && root.bluetoothEligible
                    && (entries.count > 0 || root.trimmedSearch.length > 0))
                || (!root.bluetooth && root.wifiListEligible
                    && (root.availableTotalCount > 0 || root.filteredAvailableNetworks.length > 0 || root.trimmedSearch.length > 0))
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            Label {
                text: root.bluetooth ? qsTr("Devices") : qsTr("Available")
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Label {
                objectName: "topBarWifiAvailableCount"
                text: String(entries.count)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
        }

        Label {
            objectName: "topBarConnectivityEmpty"
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            color: Kirigami.Theme.disabledTextColor
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            visible: {
                if (root.bluetooth) {
                    return entries.count === 0
                }
                if (!root.wifiListEligible) return true
                return entries.count === 0
            }
            text: {
                if (root.bluetooth) {
                    if (!root.bluetoothAvailable) return qsTr("No Bluetooth adapter available")
                    if (root.control.blocked) return qsTr("Bluetooth is blocked")
                    if (!root.control.powered) return qsTr("Turn on Bluetooth to view or pair devices")
                    if (root.trimmedSearch.length > 0)
                        return qsTr("No devices match \"%1\"").arg(root.searchQuery.trim())
                    if (root.control.discovering === true) return qsTr("Scanning for Bluetooth devices…")
                    return qsTr("No Bluetooth devices")
                }
                if (!root.wifiAvailable) return qsTr("Network service unavailable")
                if (!root.wifiHardwareOn) return qsTr("Wi-Fi is disabled by hardware switch")
                if (!root.wifiDevicePresent) return qsTr("No Wi-Fi adapter available")
                if (!root.wifiEnabled) return qsTr("Turn on Wi-Fi to view available networks")
                if (root.trimmedSearch.length > 0)
                    return qsTr("No networks match \"%1\"").arg(root.searchQuery.trim())
                if (root.control && root.control.scanning === true) return qsTr("Scanning…")
                return root.connectedNetwork !== null
                    ? qsTr("No other Wi-Fi networks found") : qsTr("No Wi-Fi networks")
            }
        }

        ListView {
            id: entries
            objectName: "topBarConnectivityEntries"
            Layout.fillWidth: true
            Layout.fillHeight: visible
            visible: root.bluetooth ? (root.bluetoothEligible && count > 0)
                : (root.wifiListEligible && count > 0)
            clip: true
            spacing: Kirigami.Units.smallSpacing * 0.75
            model: root.bluetooth
                ? root.filteredBluetoothDevices
                : root.filteredAvailableNetworks
            Accessible.name: root.bluetooth ? qsTr("Bluetooth devices") : qsTr("Available Wi-Fi networks")
            ScrollBar.vertical: PunchiVerticalScrollBar {
                id: entriesScrollBar
                objectName: "topBarConnectivityScrollBar"
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                        || event.key === Qt.Key_Up || event.key === Qt.Key_Down)
                    root.pointerEmphasis = false
            }
            delegate: FocusScope {
                id: rowContainer
                required property int index
                required property var modelData
                readonly property alias canSwitch: entry.canSwitch
                readonly property alias canDirectConnect: entry.canDirectConnect
                readonly property alias canPassphrasePrompt: entry.canPassphrasePrompt
                readonly property alias canFallbackSettings: entry.canFallbackSettings
                readonly property alias passphraseExpanded: entry.passphraseExpanded
                readonly property alias btExpanded: entry.btExpanded
                objectName: "topBarConnectivityRowContainer"
                width: Math.max(0, entries.width - entriesScrollBar.clearance)
                implicitHeight: unifiedCard.implicitHeight
                height: implicitHeight

                Rectangle {
                    id: unifiedCard
                    objectName: "topBarConnectivityUnifiedCard"
                    width: rowContainer.width
                    implicitHeight: entryColumn.implicitHeight
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius * 1.5
                    color: (entry.passphraseExpanded || entry.btExpanded)
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.03)
                    border.width: 1
                    border.color: entry.rowHasError
                        ? Kirigami.Theme.negativeTextColor
                        : ((entry.passphraseExpanded || entry.btExpanded)
                            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.72)
                            : (rowHighlight.banded
                                ? Kirigami.Theme.highlightColor
                                : Qt.alpha(Kirigami.Theme.textColor, 0.10)))

                    property real shakeOffset: 0
                    transform: Translate { x: unifiedCard.shakeOffset }

                    function triggerErrorShake(): void {
                        if (root.reducedMotion || Kirigami.Units.longDuration === 0) return
                        shakeAnim.restart()
                    }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: unifiedCard; property: "shakeOffset"; to: -6; duration: 45; easing.type: Easing.BezierSpline; easing.bezierCurve: PunchiMotion.ease }
                        NumberAnimation { target: unifiedCard; property: "shakeOffset"; to: 6; duration: 45; easing.type: Easing.BezierSpline; easing.bezierCurve: PunchiMotion.ease }
                        NumberAnimation { target: unifiedCard; property: "shakeOffset"; to: -4; duration: 45; easing.type: Easing.BezierSpline; easing.bezierCurve: PunchiMotion.ease }
                        NumberAnimation { target: unifiedCard; property: "shakeOffset"; to: 4; duration: 45; easing.type: Easing.BezierSpline; easing.bezierCurve: PunchiMotion.ease }
                        NumberAnimation { target: unifiedCard; property: "shakeOffset"; to: 0; duration: 45; easing.type: Easing.BezierSpline; easing.bezierCurve: PunchiMotion.ease }
                    }

                    Column {
                        id: entryColumn
                        width: unifiedCard.width
                        spacing: 0
                        bottomPadding: (entry.passphraseExpanded || entry.btExpanded)
                            ? Kirigami.Units.smallSpacing * 1.5 : 0

                        ItemDelegate {
                            id: entry
                            focus: !entry.passphraseExpanded && !entry.btExpanded
                            readonly property bool secure: !root.bluetooth && root.control
                                ? root.control.isSecure(rowContainer.modelData) : false
                            readonly property string security: !root.bluetooth && root.control
                                ? root.control.securityName(rowContainer.modelData) : ""
                            readonly property string networkState: !root.bluetooth && root.control
                                ? root.control.networkStatus(rowContainer.modelData) : ""
                            readonly property bool isSavedWifi: !root.bluetooth && rowContainer.modelData !== null
                                && rowContainer.modelData.known === true && rowContainer.modelData.connected !== true
                            readonly property string connectMode: !root.bluetooth && root.control !== null
                                && typeof root.control.connectMode === "function"
                                ? String(root.control.connectMode(rowContainer.modelData) || "none")
                                : "none"
                            readonly property bool canDirectConnect: !root.bluetooth && root.control !== null
                                && ((typeof root.control.connectMode === "function" && entry.connectMode === "direct")
                                    || (typeof root.control.canConnectNetwork === "function"
                                        && root.control.canConnectNetwork(rowContainer.modelData)))
                            readonly property bool canSwitch: entry.canDirectConnect
                            readonly property bool canPassphrasePrompt: entry.connectMode === "passphrase"
                            readonly property bool canFallbackSettings: !root.bluetooth && root.control !== null
                                && ((entry.isSavedWifi && root.control.switchSupported === false)
                                    || entry.connectMode === "settings")
                            readonly property bool btConnected: root.bluetooth && rowContainer.modelData !== null
                                && rowContainer.modelData.connected === true
                            readonly property bool btPaired: root.bluetooth && rowContainer.modelData !== null
                                && rowContainer.modelData.paired === true
                            readonly property bool btActionsEnabled: root.bluetooth && root.control !== null
                                && root.control.deviceActionsSupported === true
                            readonly property bool interactiveRow: root.bluetooth
                                ? (entry.btActionsEnabled && !entry.btConnected)
                                : (entry.canDirectConnect || entry.canPassphrasePrompt || entry.canFallbackSettings)
                            readonly property bool rowConnecting: root.bluetooth
                                ? (root.control !== null && typeof root.control.isDeviceBusy === "function"
                                    && root.control.isDeviceBusy(rowContainer.modelData))
                                : (root.control !== null && typeof root.control.isConnectingNetwork === "function"
                                    && root.control.isConnectingNetwork(rowContainer.modelData))
                            readonly property bool rowHasError: !root.bluetooth && root.control !== null
                                && String(root.control.connectError || "").length > 0
                                && root.control.connectErrorTarget === rowContainer.modelData
                            readonly property bool passphraseExpanded: !root.bluetooth
                                && root.passphraseTarget === rowContainer.modelData
                            readonly property bool btExpanded: root.bluetooth
                                && root.bluetoothTarget === rowContainer.modelData && !entry.btConnected
                            readonly property string displayName: String(rowContainer.modelData.name
                                || (root.bluetooth ? rowContainer.modelData.address : "") || "")

                            onRowHasErrorChanged: {
                                if (entry.rowHasError && entry.passphraseExpanded)
                                    unifiedCard.triggerErrorShake()
                            }
                            onPassphraseExpandedChanged: {
                                if (entry.passphraseExpanded) {
                                    Qt.callLater(() => entries.positionViewAtIndex(
                                        rowContainer.index, ListView.Contain))
                                } else {
                                    passphraseField.clear()
                                    revealButton.checked = false
                                    autoConnectCheck.checked = true
                                }
                            }
                            onBtExpandedChanged: {
                                if (entry.btExpanded) {
                                    Qt.callLater(() => entries.positionViewAtIndex(
                                        rowContainer.index, ListView.Contain))
                                }
                            }

                            objectName: "topBarConnectivityRow"
                            width: entryColumn.width
                            padding: Kirigami.Units.smallSpacing * 1.25
                            implicitHeight: Math.max(row.implicitHeight + topPadding + bottomPadding,
                                Kirigami.Units.gridUnit * 1.8)
                            hoverEnabled: true
                            focusPolicy: entry.interactiveRow ? Qt.StrongFocus : Qt.NoFocus
                            activeFocusOnTab: entry.interactiveRow
                            Accessible.role: entry.interactiveRow ? Accessible.Button : Accessible.ListItem
                            Accessible.name: [entry.displayName, entry.security, entry.networkState]
                                .filter(part => part.length > 0).join(", ")
                            Accessible.description: entry.canDirectConnect
                                ? (entry.isSavedWifi ? qsTr("Connect to saved network") : qsTr("Connect to open network"))
                                : entry.canPassphrasePrompt ? qsTr("Enter password to connect")
                                : entry.canFallbackSettings ? qsTr("Open network settings") : ""
                            onClicked: {
                                if (root.bluetooth) {
                                    if (!entry.btActionsEnabled || entry.btConnected) return
                                    root.bluetoothTarget = root.bluetoothTarget === rowContainer.modelData
                                        ? null : rowContainer.modelData
                                    return
                                }
                                if (entry.canDirectConnect) {
                                    root.passphraseTarget = null
                                    root.control.connectToNetwork(rowContainer.modelData)
                                } else if (entry.canPassphrasePrompt) {
                                    if (root.passphraseTarget === rowContainer.modelData) {
                                        if (!entry.rowConnecting)
                                            root.passphraseTarget = null
                                    } else {
                                        if (root.control && typeof root.control.clearConnectError === "function")
                                            root.control.clearConnectError()
                                        root.passphraseTarget = rowContainer.modelData
                                        Qt.callLater(() => {
                                            if (passphraseField && entry.passphraseExpanded)
                                                passphraseField.forceActiveFocus(Qt.TabFocusReason)
                                        })
                                    }
                                } else if (entry.canFallbackSettings) {
                                    root.passphraseTarget = null
                                    root.settingsRequested()
                                }
                            }
                            HoverHandler {
                                id: rowHover
                                onPointChanged: root.pointerEmphasis = true
                                cursorShape: entry.interactiveRow
                                    && !(root.control && root.control.connectPending)
                                    ? Qt.PointingHandCursor : Qt.ArrowCursor
                            }
                            background: PunchiPopupRowHighlight {
                                id: rowHighlight
                                objectName: "topBarNetworkRowHighlight"
                                radius: Kirigami.Units.cornerRadius * 1.5
                                borderThickness: 0
                                hovered: (rowHover.hovered || entry.hovered) && root.pointerEmphasis
                                    && entry.interactiveRow && !entry.passphraseExpanded && !entry.btExpanded
                                focused: entry.visualFocus && !root.pointerEmphasis
                                    && !entry.passphraseExpanded && !entry.btExpanded
                                pressed: entry.down && entry.interactiveRow
                                    && !entry.passphraseExpanded && !entry.btExpanded
                            }
                            contentItem: RowLayout {
                                id: row
                                spacing: Kirigami.Units.smallSpacing * 1.25

                                Rectangle {
                                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.65
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Kirigami.Units.cornerRadius
                                    color: (entry.passphraseExpanded || entry.btExpanded || entry.btConnected)
                                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                                        : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                                    Layout.alignment: Qt.AlignVCenter

                                    Kirigami.Icon {
                                        objectName: "topBarNetworkSignal"
                                        anchors.centerIn: parent
                                        source: root.bluetooth
                                            ? (root.control && typeof root.control.deviceIcon === "function"
                                                ? root.control.deviceIcon(rowContainer.modelData) : "bluetooth")
                                            : (root.control ? root.control.signalIcon(rowContainer.modelData) : "network-wireless")
                                        color: rowHighlight.marked
                                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                        width: Kirigami.Units.iconSizes.small
                                        height: Kirigami.Units.iconSizes.small
                                        Accessible.ignored: true
                                    }

                                    Kirigami.Icon {
                                        objectName: "topBarNetworkSecurity"
                                        visible: entry.secure
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 2
                                        source: "object-locked"
                                        color: rowHighlight.marked
                                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                        width: Math.max(9, Math.round(Kirigami.Units.iconSizes.small * 0.6))
                                        height: width
                                        Accessible.ignored: true
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    Label {
                                        objectName: "topBarNetworkName"
                                        Layout.fillWidth: true
                                        text: entry.displayName
                                        textFormat: Text.PlainText
                                        font.weight: (entry.passphraseExpanded || entry.btExpanded || entry.btConnected)
                                            ? Font.DemiBold : Font.Normal
                                        color: rowHighlight.marked
                                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        visible: !root.bluetooth && entry.security.length > 0
                                            && (entry.passphraseExpanded || entry.secure)
                                        text: entry.security
                                        font.family: Kirigami.Theme.smallFont.family
                                        font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                        color: rowHighlight.marked
                                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }

                                BusyIndicator {
                                    objectName: "topBarNetworkBusy"
                                    visible: entry.rowConnecting
                                    running: visible
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                    Layout.alignment: Qt.AlignVCenter
                                    Accessible.ignored: true
                                }

                                Label {
                                    objectName: "topBarNetworkState"
                                    visible: text.length > 0 && !entry.passphraseExpanded
                                    text: root.bluetooth
                                        ? (root.control && typeof root.control.deviceStateText === "function"
                                            ? root.control.deviceStateText(rowContainer.modelData)
                                            : (rowContainer.modelData.connected ? qsTr("Connected")
                                                : rowContainer.modelData.paired ? qsTr("Paired") : ""))
                                        : entry.networkState
                                    color: entry.btConnected
                                        ? Kirigami.Theme.positiveTextColor
                                        : (rowHighlight.marked
                                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor)
                                    font: Kirigami.Theme.smallFont
                                }

                                Button {
                                    objectName: "topBarBluetoothDisconnect"
                                    PunchiPointerCursor {}
                                    visible: root.bluetooth && entry.btConnected && entry.btActionsEnabled
                                    text: qsTr("Disconnect")
                                    font: Kirigami.Theme.smallFont
                                    padding: Kirigami.Units.smallSpacing * 0.75
                                    horizontalPadding: Kirigami.Units.smallSpacing * 1.25
                                    enabled: !entry.rowConnecting
                                    onClicked: if (root.control && typeof root.control.disconnectDevice === "function")
                                        root.control.disconnectDevice(rowContainer.modelData)
                                }
                            }
                        }

                        // Integrated Wi-Fi passphrase drawer inside the same unified card (zero double box).
                        ColumnLayout {
                            id: passphraseBox
                            objectName: "topBarWifiPassphraseBox"
                            visible: entry.passphraseExpanded
                            x: Kirigami.Units.smallSpacing * 1.5
                            width: Math.max(0, entryColumn.width - Kirigami.Units.smallSpacing * 3)
                            spacing: Kirigami.Units.smallSpacing

                            function submitPassphrase(): void {
                                if (!root.control || typeof root.control.connectWithPassphrase !== "function")
                                    return
                                if (passphraseField.text.length < 8 || root.control.connectPending) return
                                const secret = passphraseField.text
                                const persist = autoConnectCheck.checked
                                if (root.control.connectWithPassphrase.length >= 3)
                                    root.control.connectWithPassphrase(rowContainer.modelData, secret, persist)
                                else
                                    root.control.connectWithPassphrase(rowContainer.modelData, secret)
                            }
                            function cancelPassphrase(): void {
                                passphraseField.clear()
                                if (root.control && typeof root.control.clearConnectError === "function")
                                    root.control.clearConnectError()
                                root.passphraseTarget = null
                                entry.forceActiveFocus(Qt.BacktabFocusReason)
                            }
                            Component.onDestruction: passphraseField.clear()

                            PunchiPopupSeparator {
                                Layout.fillWidth: true
                            }

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: passphraseField.implicitHeight

                                TextField {
                                    id: passphraseField
                                    objectName: "topBarWifiPassphraseField"
                                    width: parent.width
                                    rightPadding: revealButton.width + Kirigami.Units.smallSpacing
                                    enabled: !entry.rowConnecting
                                    echoMode: revealButton.checked ? TextInput.Normal : TextInput.Password
                                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                        | Qt.ImhNoAutoUppercase
                                    placeholderText: entry.security.length > 0
                                        ? qsTr("Enter %1 password…").arg(entry.security)
                                        : qsTr("Enter password…")
                                    maximumLength: 64
                                    Accessible.name: qsTr("Password for %1").arg(entry.displayName)
                                    onTextChanged: if (entry.rowHasError && root.control
                                            && typeof root.control.clearConnectError === "function")
                                        root.control.clearConnectError()
                                    onAccepted: passphraseBox.submitPassphrase()
                                    Keys.onEscapePressed: event => {
                                        passphraseBox.cancelPassphrase()
                                        event.accepted = true
                                    }
                                }

                                ToolButton {
                                    id: revealButton
                                    objectName: "topBarWifiPassphraseReveal"
                                    PunchiPointerCursor {}
                                    anchors.right: passphraseField.right
                                    anchors.rightMargin: Kirigami.Units.smallSpacing / 2
                                    anchors.verticalCenter: passphraseField.verticalCenter
                                    checkable: true
                                    flat: true
                                    icon.name: checked ? "view-hidden" : "view-visible"
                                    icon.width: Kirigami.Units.iconSizes.small
                                    icon.height: Kirigami.Units.iconSizes.small
                                    Accessible.name: checked ? qsTr("Hide password") : qsTr("Show password")
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.smallSpacing

                                Label {
                                    objectName: "topBarWifiPassphraseInlineError"
                                    Layout.fillWidth: true
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                    color: entry.rowHasError ? Kirigami.Theme.negativeTextColor
                                        : (entry.rowConnecting ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor)
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: {
                                        if (entry.rowConnecting) return qsTr("Authenticating…")
                                        if (entry.rowHasError) {
                                            return root.control.connectError === "auth"
                                                ? qsTr("Incorrect password or authentication rejected")
                                                : qsTr("Could not connect — check password and try again")
                                        }
                                        return qsTr("Minimum 8 characters · Press Enter to connect")
                                    }
                                }

                                Label {
                                    font.family: Kirigami.Theme.smallFont.family
                                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                    color: passphraseField.text.length >= 8
                                        ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                                    textFormat: Text.PlainText
                                    text: qsTr("%1/8").arg(passphraseField.text.length)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.smallSpacing

                                CheckBox {
                                    id: autoConnectCheck
                                    objectName: "topBarWifiAutoConnect"
                                    PunchiPointerCursor {}
                                    Layout.fillWidth: true
                                    checked: true
                                    enabled: !entry.rowConnecting
                                    text: qsTr("Auto-connect")
                                    font: Kirigami.Theme.smallFont
                                }

                                Button {
                                    id: cancelButton
                                    objectName: "topBarWifiPassphraseCancel"
                                    PunchiPointerCursor {}
                                    text: qsTr("Cancel")
                                    onClicked: passphraseBox.cancelPassphrase()
                                }

                                Button {
                                    id: connectButton
                                    objectName: "topBarWifiPassphraseConnect"
                                    PunchiPointerCursor {}
                                    text: entry.rowConnecting ? qsTr("Connecting…") : qsTr("Connect")
                                    highlighted: true
                                    enabled: passphraseField.text.length >= 8
                                        && !(root.control && root.control.connectPending)
                                    onClicked: passphraseBox.submitPassphrase()
                                }
                            }
                        }

                        // Unified inline action drawer for Paired and Available Bluetooth devices.
                        ColumnLayout {
                            id: btActionBox
                            objectName: "topBarBluetoothActionBox"
                            visible: entry.btExpanded
                            x: Kirigami.Units.smallSpacing * 1.5
                            width: Math.max(0, entryColumn.width - Kirigami.Units.smallSpacing * 3)
                            spacing: Kirigami.Units.smallSpacing

                            PunchiPopupSeparator {
                                Layout.fillWidth: true
                            }

                            Label {
                                visible: !entry.btPaired
                                Layout.fillWidth: true
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                color: Kirigami.Theme.disabledTextColor
                                wrapMode: Text.WordWrap
                                textFormat: Text.PlainText
                                text: qsTr("System pairing confirms PINs through KDE Bluetooth if required.")
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.smallSpacing

                                Button {
                                    objectName: "topBarBluetoothForget"
                                    PunchiPointerCursor {}
                                    visible: entry.btPaired
                                    enabled: !entry.rowConnecting
                                    text: qsTr("Forget")
                                    onClicked: {
                                        if (root.control && typeof root.control.forgetDevice === "function")
                                            root.control.forgetDevice(rowContainer.modelData)
                                        root.bluetoothTarget = null
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Button {
                                    objectName: "topBarBluetoothCancel"
                                    PunchiPointerCursor {}
                                    text: entry.rowConnecting && !entry.btPaired ? qsTr("Cancel Pairing") : qsTr("Cancel")
                                    onClicked: {
                                        if (entry.rowConnecting && !entry.btPaired
                                                && root.control && typeof root.control.cancelPairDevice === "function")
                                            root.control.cancelPairDevice(rowContainer.modelData)
                                        root.bluetoothTarget = null
                                        entry.forceActiveFocus(Qt.BacktabFocusReason)
                                    }
                                }

                                Button {
                                    objectName: entry.btPaired ? "topBarBluetoothConnect" : "topBarBluetoothPair"
                                    PunchiPointerCursor {}
                                    highlighted: true
                                    enabled: !entry.rowConnecting
                                    text: entry.btPaired
                                        ? (entry.rowConnecting ? qsTr("Connecting…") : qsTr("Connect"))
                                        : (entry.rowConnecting ? qsTr("Pairing…") : qsTr("Pair & Connect"))
                                    onClicked: {
                                        if (!root.control) return
                                        if (entry.btPaired && typeof root.control.connectDevice === "function")
                                            root.control.connectDevice(rowContainer.modelData)
                                        else if (!entry.btPaired && typeof root.control.pairDevice === "function")
                                            root.control.pairDevice(rowContainer.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: !entries.visible
            visible: !entries.visible
        }
    }
}
