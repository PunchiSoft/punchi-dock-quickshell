// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

FocusScope {
    id: root
    objectName: "topBarConnectivityDetail"
    property bool pointerEmphasis: true
    // The expanding surface is a sibling that grows over the card. Keep the
    // detail content above it; equal z let the surface paint over the rows.
    z: 1
    required property bool bluetooth
    property var control: null
    property bool searchExpanded: false
    property string searchQuery: ""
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
    readonly property int availableTotalCount: !root.bluetooth && root.wifiListEligible
        && root.control && root.control.availableNetworks
        ? root.control.availableNetworks.length : 0
    signal backRequested()
    signal settingsRequested()
    function focusFirst(): void { backButton.forceActiveFocus(Qt.PopupFocusReason) }
    function openSearch(): void {
        if (root.bluetooth || !root.wifiListEligible) return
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
        if (!root.bluetooth && root.control)
            wifiSwitch.checked = root.control.enabled === true
    }
    onVisibleChanged: {
        if (!root.visible) {
            root.dismissSearch(false)
            if (root.control && typeof root.control.clearConnectError === "function")
                root.control.clearConnectError()
        }
    }
    onBluetoothChanged: root.dismissSearch(false)
    onWifiListEligibleChanged: if (!root.wifiListEligible) root.dismissSearch(false)
    onControlChanged: root.syncWifiChecked()
    Component.onCompleted: root.syncWifiChecked()
    Keys.onEscapePressed: event => {
        if (!root.bluetooth && root.searchExpanded) {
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
                visible: !root.bluetooth
                enabled: root.wifiListEligible
                checkable: true
                checked: root.searchExpanded
                icon.name: "system-search-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Search networks")
                onClicked: {
                    if (root.searchExpanded) root.dismissSearch(true)
                    else root.openSearch()
                }
            }
            ToolButton {
                id: scanButton
                objectName: "topBarWifiScanButton"
                PunchiPointerCursor {}
                visible: !root.bluetooth && root.control !== null
                    && root.control.scannerSupported === true
                enabled: root.wifiListEligible
                icon.name: "view-refresh-symbolic"
                icon.color: Kirigami.Theme.textColor
                Accessible.name: qsTr("Scan for networks")
                onClicked: if (root.control) root.control.refreshScan()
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
                    if (!root.bluetooth && root.control && checked !== root.control.enabled)
                        root.control.setEnabled(checked)
                }
                readonly property Connections stateChanges: Connections {
                    target: !root.bluetooth ? root.control : null
                    function onEnabledChanged() { if (!wifiSwitch.pressed) root.syncWifiChecked() }
                    function onPendingChanged() { if (!root.control.pending) root.syncWifiChecked() }
                    function onErrorCodeChanged() { root.syncWifiChecked() }
                }
            }
        }

        Label {
            visible: root.bluetooth
            Layout.fillWidth: true
            text: root.control ? root.control.statusText : qsTr("Unavailable")
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }

        RowLayout {
            id: searchRow
            objectName: "topBarWifiSearchRow"
            visible: !root.bluetooth && root.searchExpanded && root.wifiListEligible
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2
            TextField {
                id: searchField
                objectName: "topBarWifiSearchField"
                Layout.fillWidth: true
                placeholderText: qsTr("Search networks…")
                Accessible.name: qsTr("Search Wi-Fi networks")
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
            radius: Kirigami.Units.cornerRadius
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
                Kirigami.Icon {
                    objectName: "topBarNetworkSignal"
                    source: root.connectedNetwork && root.control
                        ? root.control.signalIcon(root.connectedNetwork) : "network-wireless"
                    color: Kirigami.Theme.textColor
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }
                ColumnLayout {
                    Layout.fillWidth: true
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
                Kirigami.Icon {
                    objectName: "topBarNetworkSecurity"
                    visible: root.connectedNetwork !== null && root.control !== null
                        && root.control.isSecure(root.connectedNetwork)
                    source: "object-locked"
                    color: Kirigami.Theme.textColor
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    Layout.alignment: Qt.AlignVCenter
                    Accessible.ignored: true
                }
            }
        }

        RowLayout {
            objectName: "topBarWifiConnectFeedback"
            visible: !root.bluetooth && root.control !== null
                && String(root.control.connectError || "").length > 0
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
                Accessible.name: qsTr("Network settings")
                onClicked: root.settingsRequested()
            }
        }

        RowLayout {
            objectName: "topBarWifiAvailableHeader"
            visible: !root.bluetooth && root.wifiListEligible
                && (root.availableTotalCount > 0 || root.filteredAvailableNetworks.length > 0 || root.trimmedSearch.length > 0)
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            Label {
                text: qsTr("Available")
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
                    return entries.count === 0 && root.control !== null && root.control.available
                        && root.control.powered && !root.control.blocked
                }
                if (!root.wifiListEligible) return true
                return entries.count === 0
            }
            text: {
                if (root.bluetooth) return qsTr("No Bluetooth devices")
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
            visible: root.bluetooth || (root.wifiListEligible && count > 0)
            clip: true
            model: root.bluetooth
                ? (root.control ? root.control.devices || [] : [])
                : root.filteredAvailableNetworks
            Accessible.name: root.bluetooth ? qsTr("Bluetooth devices") : qsTr("Available Wi-Fi networks")
            ScrollBar.vertical: ScrollBar {}
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                        || event.key === Qt.Key_Up || event.key === Qt.Key_Down)
                    root.pointerEmphasis = false
            }
            delegate: ItemDelegate {
                id: entry
                required property var modelData
                readonly property bool secure: !root.bluetooth && root.control
                    ? root.control.isSecure(entry.modelData) : false
                readonly property string security: !root.bluetooth && root.control
                    ? root.control.securityName(entry.modelData) : ""
                readonly property string networkState: !root.bluetooth && root.control
                    ? root.control.networkStatus(entry.modelData) : ""
                readonly property bool isSavedWifi: !root.bluetooth && entry.modelData !== null
                    && entry.modelData.known === true && entry.modelData.connected !== true
                readonly property bool canSwitch: !root.bluetooth && root.control !== null
                    && typeof root.control.canConnectNetwork === "function"
                    && root.control.canConnectNetwork(entry.modelData)
                readonly property bool canFallbackSettings: entry.isSavedWifi
                    && root.control !== null && root.control.switchSupported === false
                readonly property bool rowConnecting: !root.bluetooth && root.control !== null
                    && typeof root.control.isConnectingNetwork === "function"
                    && root.control.isConnectingNetwork(entry.modelData)
                readonly property string displayName: String(entry.modelData.name
                    || (root.bluetooth ? entry.modelData.address : "") || "")
                objectName: "topBarConnectivityRow"
                width: entries.width
                padding: Kirigami.Units.smallSpacing
                implicitHeight: Math.max(row.implicitHeight + topPadding + bottomPadding,
                    Kirigami.Units.gridUnit * 1.5)
                hoverEnabled: true
                focusPolicy: (entry.canSwitch || entry.canFallbackSettings)
                    ? Qt.StrongFocus : Qt.NoFocus
                activeFocusOnTab: entry.canSwitch || entry.canFallbackSettings
                Accessible.role: (entry.canSwitch || entry.canFallbackSettings)
                    ? Accessible.Button : Accessible.ListItem
                Accessible.name: [entry.displayName, entry.security, entry.networkState]
                    .filter(part => part.length > 0).join(", ")
                Accessible.description: entry.canSwitch ? qsTr("Connect to saved network")
                    : entry.canFallbackSettings ? qsTr("Open network settings") : ""
                onClicked: {
                    if (entry.canSwitch) root.control.connectToNetwork(entry.modelData)
                    else if (entry.canFallbackSettings) root.settingsRequested()
                }
                HoverHandler {
                    id: rowHover
                    onPointChanged: root.pointerEmphasis = true
                    cursorShape: (entry.canSwitch || entry.canFallbackSettings)
                        && !(root.control && root.control.connectPending)
                        ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                background: PunchiPopupRowHighlight {
                    id: rowHighlight
                    objectName: "topBarNetworkRowHighlight"
                    hovered: (rowHover.hovered || entry.hovered) && root.pointerEmphasis
                    focused: entry.visualFocus && !root.pointerEmphasis
                    pressed: entry.down && (entry.canSwitch || entry.canFallbackSettings)
                }
                contentItem: RowLayout {
                    id: row
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        objectName: "topBarNetworkSignal"
                        visible: !root.bluetooth
                        source: !root.bluetooth && root.control
                            ? root.control.signalIcon(entry.modelData) : ""
                        color: rowHighlight.marked
                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }
                    Kirigami.Icon {
                        objectName: "topBarNetworkSecurity"
                        visible: entry.secure
                        source: "object-locked"
                        color: rowHighlight.marked
                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.ignored: true
                    }
                    Label {
                        objectName: "topBarNetworkName"
                        Layout.fillWidth: true
                        text: entry.displayName
                        textFormat: Text.PlainText
                        color: rowHighlight.marked
                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        elide: Text.ElideRight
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
                        visible: text.length > 0
                        text: root.bluetooth
                            ? (entry.modelData.connected ? qsTr("Connected")
                                : entry.modelData.paired ? qsTr("Paired") : "")
                            : entry.networkState
                        color: rowHighlight.marked
                            ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.disabledTextColor
                        font: Kirigami.Theme.smallFont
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
