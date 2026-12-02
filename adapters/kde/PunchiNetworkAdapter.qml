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
    readonly property string connectionName: {
        if (!root.connected) return ""
        for (const network of root.networks)
            if (network && network.connected === true) return String(network.name || "")
        return ""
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
    onActiveChanged: if (!root.active) root.setScannerEnabled(false)
}
