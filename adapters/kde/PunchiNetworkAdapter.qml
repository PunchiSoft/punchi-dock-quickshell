// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Networking
import Punchi.Kde as Native

// Wi-Fi state of NetworkManager through Quickshell's networking provider. The
// adapter is the only place that touches the NetworkManager model; the service
// owns the pending/confirmation presentation rule.
QtObject {
    id: root
    property bool active: false
    readonly property ObjectModel deviceModel: Networking.devices
    readonly property var deviceList: root.deviceModel ? root.deviceModel.values : []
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
    readonly property Native.WifiConnector connector: Native.WifiConnector {}
    readonly property Native.NetworkRadioControl radioControl: Native.NetworkRadioControl {
        active: root.active
        deviceName: root.wifiDevice ? String(root.wifiDevice.name || "") : ""
    }
    readonly property bool wwanHardwareEnabled: root.radioControl.wwanHardwareEnabled
    readonly property bool wwanEnabled: root.radioControl.wwanEnabled
    readonly property bool hotspotSupported: root.wifiDevice !== null && root.radioControl.hotspotSupported
    readonly property bool hotspotActive: root.radioControl.hotspotActive
    readonly property bool hotspotBusy: root.radioControl.hotspotBusy
    readonly property bool hotspotHasSavedConnection: root.radioControl.hotspotHasSavedConnection
    readonly property string hotspotSsid: root.radioControl.hotspotSsid
    readonly property string hotspotError: root.radioControl.hotspotError
    readonly property bool networkConnectSupported: root.wifiDevice !== null
    readonly property bool passphraseConnectSupported: root.wifiDevice !== null
        && String(root.wifiDevice.name || "").length > 0
    signal connectRequestFailed(var network, string errorCode)
    readonly property Connections connectorChanges: Connections {
        target: root.connector
        function onRequestFinished(accepted, errorCode) {
            if (!accepted && root.trackedNetwork)
                root.connectRequestFailed(root.trackedNetwork, errorCode)
        }
    }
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
    function isOpenNetwork(network): bool {
        return !!network && (network.security === WifiSecurityType.Open
            || network.security === WifiSecurityType.Owe)
    }
    function requiresPassphrase(network): bool {
        return !!network && (network.security === WifiSecurityType.Wpa2Psk
            || network.security === WifiSecurityType.WpaPsk
            || network.security === WifiSecurityType.Sae)
    }
    function keyMgmtFor(network): string {
        if (!network) return ""
        if (network.security === WifiSecurityType.Sae) return "sae"
        if (network.security === WifiSecurityType.Wpa2Psk
                || network.security === WifiSecurityType.WpaPsk)
            return "wpa-psk"
        return ""
    }
    function securityName(network): string {
        return network ? WifiSecurityType.toString(network.security) : ""
    }
    function connectMode(network): string {
        if (!root.available || !root.wirelessEnabled || !root.wirelessHardwareEnabled
                || root.wifiDevice === null || !network
                || root.networks.indexOf(network) === -1
                || network.connected === true)
            return "none"
        if (network.known === true || root.isOpenNetwork(network))
            return typeof network.connect === "function" ? "direct" : "none"
        if (root.requiresPassphrase(network))
            return root.passphraseConnectSupported ? "passphrase" : "settings"
        return "settings"
    }
    function canConnectNetwork(network): bool {
        return root.connectMode(network) === "direct"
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
    function disconnectNetwork(network): bool {
        const target = network || root.connectedNetwork
        if (!target) return false
        if (typeof target.disconnect === "function") {
            target.disconnect()
            root.changed()
            return true
        }
        if (root.wifiDevice && typeof root.wifiDevice.disconnect === "function") {
            root.wifiDevice.disconnect()
            root.changed()
            return true
        }
        return false
    }
    function connectNetworkWithPassphrase(network, passphrase, autoConnect): bool {
        if (root.connectMode(network) !== "passphrase") return false
        const deviceName = root.wifiDevice ? String(root.wifiDevice.name || "") : ""
        const ssid = String(network.name || "")
        const keyMgmt = root.keyMgmtFor(network)
        if (deviceName.length === 0 || ssid.length === 0 || keyMgmt.length === 0) return false
        const persist = autoConnect === undefined ? true : autoConnect === true
        root.trackedNetwork = network
        if (!root.connector.connectWithPassphrase(deviceName, ssid, keyMgmt, String(passphrase || ""), persist))
            return false
        root.changed()
        return true
    }
    function setWwanEnabled(enabled: bool): bool {
        return root.radioControl.setWwanEnabled(enabled)
    }
    function startSavedHotspot(): bool {
        return root.radioControl.startSavedHotspot()
    }
    function startHotspot(ssid: string, passphrase: string): bool {
        return root.radioControl.startHotspot(ssid, passphrase)
    }
    function stopHotspot(): bool {
        return root.radioControl.stopHotspot()
    }
    function clearHotspotError(): void {
        root.radioControl.clearHotspotError()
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
    readonly property Connections radioChanges: Connections {
        target: root.radioControl
        function onWwanChanged() { root.changed() }
        function onHotspotChanged() { root.changed() }
        function onHotspotBusyChanged() { root.changed() }
        function onHotspotErrorChanged() { root.changed() }
    }
    onDeviceListChanged: root.changed()
    // Disabling the top panel destroys the consumers before a detail can call
    // setScanning(false); stop the provider that outlives the view.
    onActiveChanged: if (!root.active) {
        root.connector.cancel()
        root.trackedNetwork = null
        root.setScannerEnabled(false)
    }
}
