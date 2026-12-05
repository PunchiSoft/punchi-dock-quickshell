// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell.Networking

// Wi-Fi state of NetworkManager through Quickshell's networking provider. The
// adapter is the only place that touches the NetworkManager model; the service
// owns the pending/confirmation presentation rule.
QtObject {
    id: root
    property bool active: false
    readonly property var deviceList: {
        const model = Networking.devices
        return model && model.values ? model.values : []
    }
    readonly property var wifiDevice: {
        for (const device of root.deviceList)
            if (device && device.type === DeviceType.Wifi) return device
        return null
    }
    readonly property bool available: root.active
        && Networking.backend !== NetworkBackendType.None
    readonly property bool wirelessEnabled: root.active && Networking.wifiEnabled === true
    readonly property bool wirelessHardwareEnabled: root.active
        && Networking.wifiHardwareEnabled === true
    readonly property bool connected: root.active && root.wifiDevice !== null
        && root.wifiDevice.connected === true
    readonly property var networks: root.wirelessEnabled && root.wifiDevice
        ? root.wifiDevice.networks.values : []
    // Quickshell only exposes known or connected networks while the scanner is
    // off. The detail keeps it on while it is visible so the list is the set of
    // networks that actually exist around the machine.
    readonly property bool scannerEnabled: root.wifiDevice
        ? root.wifiDevice.scannerEnabled === true : false
    // Debian 13 carries Quickshell 0.3.0; older or differently built providers
    // may not expose the scanner. Detect the member instead of assuming it.
    readonly property bool scannerSupported: root.wifiDevice !== null
        && "scannerEnabled" in root.wifiDevice
    readonly property bool devicePresent: root.wifiDevice !== null
    // Name of the connected network as NetworkManager reports it. Empty while
    // disconnected, so the view never invents a network name.
    readonly property var connectedNetwork: {
        if (!root.connected) return null
        for (const network of root.networks)
            if (network && network.connected === true) return network
        return null
    }
    readonly property string connectionName: root.connectedNetwork
        ? String(root.connectedNetwork.name || "") : ""
    // Read the live connected network object; do not copy signal strength at open.
    readonly property real signalStrength: root.connectedNetwork
        && Number.isFinite(Number(root.connectedNetwork.signalStrength))
        && Number(root.connectedNetwork.signalStrength) >= 0
        ? Math.max(0, Math.min(1, Number(root.connectedNetwork.signalStrength))) : -1
    readonly property bool connecting: !root.connected && root.networks.some(
        network => network && network.stateChanging === true)
    property var trackedNetwork: null
    readonly property bool networkConnectSupported: root.wifiDevice !== null
    readonly property Connections connectedNetworkChanges: Connections {
        target: root.connectedNetwork
        function onSignalStrengthChanged() { root.changed() }
    }
    readonly property Connections trackedNetworkChanges: Connections {
        target: root.trackedNetwork
        function onConnectedChanged() { root.changed() }
        function onStateChanged() { root.changed() }
        function onStateChangingChanged() { root.changed() }
        function onNmReasonChanged() { root.changed() }
    }
    signal changed()

    function setWirelessEnabled(enabled: bool): bool {
        if (!root.available || !root.wirelessHardwareEnabled) return false
        Networking.requestSetWifiEnabled(enabled)
        return true
    }
    function setScannerEnabled(enabled: bool): bool {
        if (!root.scannerSupported) return false
        if (root.wifiDevice.scannerEnabled === enabled) return true
        root.wifiDevice.scannerEnabled = enabled
        return true
    }
    // WifiSecurityType is a Quickshell enum; keeping the comparison here means
    // the service and the view never spell a numeric security value.
    function isSecure(network): bool {
        return !!network && network.security !== WifiSecurityType.Open
    }
    function securityName(network): string {
        return network ? WifiSecurityType.toString(network.security) : ""
    }
    function canConnectNetwork(network): bool {
        return root.available && root.wirelessEnabled && root.wirelessHardwareEnabled
            && root.wifiDevice !== null && !!network
            && root.networks.indexOf(network) !== -1
            && network.connected !== true && network.known === true
            && typeof network.connect === "function"
    }
    function connectFailureCode(network): string {
        if (!network || network.nmReason === undefined || network.nmReason === null) return ""
        switch (network.nmReason) {
        case NMConnectionStateReason.None:
        case NMConnectionStateReason.Unknown:
        case NMConnectionStateReason.UserDisconnected:
            return ""
        case NMConnectionStateReason.ConnectTimeout:
            return "timeout"
        case NMConnectionStateReason.NoSecrets:
        case NMConnectionStateReason.LoginFailed:
            return "auth"
        case NMConnectionStateReason.ConnectionRemoved:
        case NMConnectionStateReason.DeviceRemoved:
            return "disappeared"
        default:
            return "rejected"
        }
    }
    function connectNetwork(network): bool {
        if (!root.canConnectNetwork(network)) return false
        root.trackedNetwork = network
        network.connect()
        root.changed()
        return true
    }
    readonly property Connections networkingChanges: Connections {
        target: Networking
        function onWifiEnabledChanged() { root.changed() }
        function onWifiHardwareEnabledChanged() { root.changed() }
    }
    readonly property Connections deviceChanges: Connections {
        target: root.wifiDevice
        function onConnectedChanged() { root.changed() }
        function onScannerEnabledChanged() { root.changed() }
    }
    readonly property Connections networkChanges: Connections {
        target: root.wifiDevice ? root.wifiDevice.networks : null
        function onValuesChanged() { root.changed() }
    }
    onDeviceListChanged: root.changed()
    // Disabling the top panel destroys the consumers before a detail can call
    // setScanning(false); stop the provider that outlives the view.
    onActiveChanged: if (!root.active) {
        root.trackedNetwork = null
        root.setScannerEnabled(false)
    }
}
