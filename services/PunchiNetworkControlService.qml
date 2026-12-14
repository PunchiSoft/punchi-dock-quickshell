// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Wi-Fi radio switch of the default NetworkManager provider. The switch shows
// the provider's confirmed state, never the requested one: a request stays
// pending until the provider reports that value, and a request that never
// arrives keeps the old state with an explicit failure.
QtObject {
    id: root
    property var provider: null
    // The provider only exposes known or connected networks while its scanner
    // is off. Sort the scanner's list once here so the view does not encode
    // NetworkManager ordering.
    readonly property var networks: {
        const raw = root.provider && root.provider.networks
            ? root.provider.networks : []
        const list = []
        for (let i = 0; i < raw.length; ++i) {
            if (raw[i]) list.push(raw[i])
        }
        list.sort((a, b) => {
            const aConnected = a && a.connected === true
            const bConnected = b && b.connected === true
            if (aConnected !== bConnected) return aConnected ? -1 : 1
            const aSignal = a ? Number(a.signalStrength) || 0 : 0
            const bSignal = b ? Number(b.signalStrength) || 0 : 0
            if (aSignal !== bSignal) return bSignal - aSignal
            const aName = a ? String(a.name || "") : ""
            const bName = b ? String(b.name || "") : ""
            return aName < bName ? -1 : aName > bName ? 1 : 0
        })
        return list
    }
    readonly property var connectedNetwork: {
        for (const network of root.networks)
            if (network && network.connected === true) return network
        return root.provider && root.provider.connectedNetwork
            ? root.provider.connectedNetwork : null
    }
    readonly property var availableNetworks: {
        const list = []
        for (const network of root.networks) {
            if (network && network !== root.connectedNetwork && network.connected !== true)
                list.push(network)
        }
        return list
    }
    readonly property bool scanning: root.provider !== null
        && root.provider.scannerEnabled === true
    readonly property bool devicePresent: root.provider !== null
        && root.provider.devicePresent === true
    readonly property bool scannerSupported: root.provider !== null
        && root.provider.scannerSupported === true
    property bool pending: false
    property bool requestedValue: false
    property string errorCode: ""
    property var pendingConnectTarget: null
    property string pendingConnectName: ""
    property bool pendingSawChanging: false
    readonly property bool connectPending: root.pendingConnectTarget !== null
    property string connectError: ""
    property string connectErrorName: ""
    property var connectErrorTarget: null
    readonly property bool disconnectSupported: root.provider !== null
        && (typeof root.provider.disconnectNetwork === "function"
            || (root.connectedNetwork !== null && typeof root.connectedNetwork.disconnect === "function"))
    readonly property bool switchSupported: root.provider !== null
        && typeof root.provider.connectNetwork === "function"
        && (root.provider.networkConnectSupported === undefined || root.provider.networkConnectSupported === true)
    readonly property bool available: root.provider !== null
        && root.provider.available === true
    readonly property bool hardwareEnabled: root.available
        && root.provider.wirelessHardwareEnabled === true
    readonly property bool enabled: root.available
        && root.provider.wirelessEnabled === true
    readonly property bool connected: root.available && root.provider.connected === true
    readonly property real signalStrength: root.connected && root.provider
        && Number.isFinite(Number(root.provider.signalStrength))
        && Number(root.provider.signalStrength) >= 0
        ? Math.max(0, Math.min(1, Number(root.provider.signalStrength))) : -1
    readonly property bool connecting: root.available && root.provider.connecting === true
    readonly property string connectionName: root.connected
        ? String(root.provider.connectionName || "") : ""
    readonly property bool actionEnabled: root.available && root.hardwareEnabled && !root.pending
    readonly property bool wwanHardwareEnabled: root.available
        && root.provider.wwanHardwareEnabled === true
    readonly property bool wwanEnabled: root.wwanHardwareEnabled
        && root.provider.wwanEnabled === true
    readonly property bool hotspotSupported: root.available && root.devicePresent
        && root.provider.hotspotSupported === true
    readonly property bool hotspotActive: root.hotspotSupported
        && root.provider.hotspotActive === true
    readonly property bool hotspotBusy: root.hotspotSupported
        && root.provider.hotspotBusy === true
    readonly property bool hotspotHasSavedConnection: root.hotspotSupported
        && root.provider.hotspotHasSavedConnection === true
    readonly property string hotspotSsid: root.hotspotSupported
        && root.provider.hotspotSsid && String(root.provider.hotspotSsid).length > 0
        ? String(root.provider.hotspotSsid) : qsTr("PunchiHotspot")
    readonly property string hotspotError: root.hotspotSupported && root.provider.hotspotError
        ? String(root.provider.hotspotError) : ""
    readonly property bool hotspotActionEnabled: root.hotspotSupported && root.hardwareEnabled
        && root.enabled && !root.hotspotBusy
    readonly property string statusText: {
        if (!root.available) return qsTr("Unavailable")
        if (!root.hardwareEnabled) return qsTr("Radio blocked")
        if (root.pending) return qsTr("Applying")
        if (root.errorCode.length > 0) return qsTr("Not confirmed")
        if (root.hotspotActive) return qsTr("Hotspot · %1").arg(root.hotspotSsid)
        if (root.connecting) return qsTr("Connecting")
        if (root.connected)
            return root.connectionName.length > 0 ? root.connectionName : qsTr("Connected")
        return root.enabled ? qsTr("On") : qsTr("Off")
    }
    readonly property string iconName: !root.available || !root.hardwareEnabled || !root.enabled
        ? "network-wireless-off"
        : root.hotspotActive ? "network-wireless-hotspot-symbolic"
        : root.connected ? root.strengthIcon(root.signalStrength) : "network-wireless-disconnected"
    signal changed()
    readonly property Connections providerChanges: Connections {
        target: root.provider
        ignoreUnknownSignals: true
        function onChanged() {
            if (root.pending && root.provider.wirelessEnabled === root.requestedValue)
                root.finish(true, "")
            root.evaluatePendingConnect()
            root.changed()
        }
        function onConnectRequestFailed(network, errorCode) {
            if (root.connectPending && (!network || network === root.pendingConnectTarget))
                root.finishConnect(false, String(errorCode || "rejected"))
        }
    }
    onNetworksChanged: root.evaluatePendingConnect()
    onAvailableChanged: root.evaluatePendingConnect()
    onHardwareEnabledChanged: root.evaluatePendingConnect()
    onEnabledChanged: {
        if (!root.enabled) root.clearConnectError()
        root.evaluatePendingConnect()
    }
    // A bounded wait keeps a provider that silently ignores the request from
    // leaving the control pending forever. The state stays the provider's.
    readonly property Timer confirmationTimer: Timer {
        interval: 20000
        repeat: false
        onTriggered: if (root.pending) root.finish(false, "timeout")
    }
    readonly property Timer connectTimer: Timer {
        interval: 25000
        repeat: false
        onTriggered: if (root.connectPending) root.finishConnect(false, "timeout")
    }
    function finish(success: bool, error: string): void {
        root.pending = false
        root.errorCode = success ? "" : error
        root.confirmationTimer.stop()
    }
    function clearConnectError(): void {
        root.connectError = ""
        root.connectErrorName = ""
        root.connectErrorTarget = null
    }
    function setWwanEnabled(enabled: bool): bool {
        if (!root.wwanHardwareEnabled || !root.provider
                || typeof root.provider.setWwanEnabled !== "function")
            return false
        return root.provider.setWwanEnabled(enabled)
    }
    function startHotspot(ssid: string, passphrase: string): bool {
        if (!root.hotspotActionEnabled || !root.provider
                || typeof root.provider.startHotspot !== "function")
            return false
        return root.provider.startHotspot(ssid, passphrase)
    }
    function stopHotspot(): bool {
        if (!root.hotspotSupported || root.hotspotBusy || !root.provider
                || typeof root.provider.stopHotspot !== "function")
            return false
        return root.provider.stopHotspot()
    }
    function toggleHotspot(): bool {
        if (root.hotspotActive) return root.stopHotspot()
        if (!root.hotspotActionEnabled || !root.hotspotHasSavedConnection
                || !root.provider || typeof root.provider.startSavedHotspot !== "function")
            return false
        return root.provider.startSavedHotspot()
    }
    function clearHotspotError(): void {
        if (root.provider && typeof root.provider.clearHotspotError === "function")
            root.provider.clearHotspotError()
    }
    function finishConnect(success: bool, error: string): void {
        const target = root.pendingConnectTarget
        const targetName = root.pendingConnectName
        root.pendingConnectTarget = null
        root.pendingConnectName = ""
        root.pendingSawChanging = false
        root.connectTimer.stop()
        if (success) {
            root.clearConnectError()
        } else {
            root.connectError = error
            root.connectErrorName = targetName
            root.connectErrorTarget = target
        }
    }
    function connectMode(network): string {
        if (!root.available || !root.hardwareEnabled || !root.enabled || !network
                || network.connected === true)
            return "none"
        if (root.provider && typeof root.provider.connectMode === "function")
            return String(root.provider.connectMode(network) || "none")
        const openUnsaved = network.known !== true && !root.isSecure(network)
        if (network.known === true || openUnsaved) {
            if (root.provider && typeof root.provider.canConnectNetwork === "function")
                return root.provider.canConnectNetwork(network) ? "direct" : "none"
            return root.switchSupported ? "direct" : "none"
        }
        if (root.provider && typeof root.provider.connectNetworkWithPassphrase === "function") {
            if (typeof root.provider.requiresPassphrase !== "function"
                    || root.provider.requiresPassphrase(network))
                return "passphrase"
            return "settings"
        }
        return "none"
    }
    function canConnectNetwork(network): bool {
        if (!root.available || !root.hardwareEnabled || !root.enabled || !network)
            return false
        if (network.connected === true) return false
        if (root.provider && typeof root.provider.connectMode === "function")
            return root.provider.connectMode(network) === "direct"
        if (network.known !== true && root.isSecure(network)) return false
        if (root.provider && typeof root.provider.canConnectNetwork === "function")
            return root.provider.canConnectNetwork(network)
        return root.switchSupported
    }
    function isConnectingNetwork(network): bool {
        return !!network && (network === root.pendingConnectTarget || network.stateChanging === true)
    }
    function connectToNetwork(network): bool {
        if (root.connectPending || !root.canConnectNetwork(network)) return false
        root.clearConnectError()
        root.pendingConnectTarget = network
        root.pendingConnectName = String(network.name || "")
        root.pendingSawChanging = network.stateChanging === true
        if (!root.provider.connectNetwork(network)) {
            root.finishConnect(false, "unavailable")
            return false
        }
        root.connectTimer.restart()
        root.evaluatePendingConnect()
        return true
    }
    function disconnectNetwork(network): bool {
        const target = network || root.connectedNetwork
        if (!target || target.connected !== true) return false
        if (root.provider && typeof root.provider.disconnectNetwork === "function")
            return root.provider.disconnectNetwork(target)
        if (typeof target.disconnect === "function") {
            target.disconnect()
            return true
        }
        return false
    }
    function connectWithPassphrase(network, passphrase, autoConnect): bool {
        if (root.connectPending || root.connectMode(network) !== "passphrase") return false
        const secret = String(passphrase || "")
        if (secret.length === 0) {
            root.pendingConnectTarget = network
            root.pendingConnectName = String(network.name || "")
            root.finishConnect(false, "auth")
            return false
        }
        if (!root.provider || typeof root.provider.connectNetworkWithPassphrase !== "function")
            return false
        root.clearConnectError()
        root.pendingConnectTarget = network
        root.pendingConnectName = String(network.name || "")
        root.pendingSawChanging = network.stateChanging === true
        const persist = autoConnect === undefined ? true : autoConnect === true
        const dispatched = root.provider.connectNetworkWithPassphrase.length >= 3
            ? root.provider.connectNetworkWithPassphrase(network, secret, persist)
            : root.provider.connectNetworkWithPassphrase(network, secret)
        if (!dispatched) {
            if (root.connectPending)
                root.finishConnect(false, "auth")
            return false
        }
        root.connectTimer.restart()
        root.evaluatePendingConnect()
        return true
    }
    function evaluatePendingConnect(): void {
        const target = root.pendingConnectTarget
        if (!target) return
        if (!root.available || !root.hardwareEnabled || !root.enabled) {
            root.finishConnect(false, "unavailable")
            return
        }
        if (root.connected && root.pendingConnectName.length > 0
                && root.connectionName === root.pendingConnectName) {
            root.finishConnect(true, "")
            return
        }
        if (root.networks.indexOf(target) === -1) {
            root.finishConnect(false, "disappeared")
            if (root.scannerSupported) root.refreshScan()
            return
        }
        if (target.connected === true) {
            root.finishConnect(true, "")
            return
        }
        if (target.stateChanging === true) root.pendingSawChanging = true
        const failureCode = root.provider && typeof root.provider.connectFailureCode === "function"
            ? String(root.provider.connectFailureCode(target) || "")
            : String(target.connectFailureCode || "")
        if (failureCode.length > 0) {
            root.finishConnect(false, failureCode)
            return
        }
        if (root.pendingSawChanging && target.stateChanging === false)
            root.finishConnect(false, "rejected")
    }
    function setEnabled(enabled: bool): bool {
        if (!root.actionEnabled) return false
        if (root.provider.wirelessEnabled === enabled) return true
        root.requestedValue = enabled
        root.pending = true
        root.errorCode = ""
        if (!root.provider.setWirelessEnabled(enabled)) {
            root.finish(false, "unavailable")
            return false
        }
        root.confirmationTimer.restart()
        return true
    }
    // The scanner lives while the Wi-Fi detail is visible. Starting requires a
    // usable radio; stopping is always allowed so a closing surface cannot
    // leave NetworkManager scanning in the background.
    function setScanning(enabled: bool): bool {
        if (!enabled) root.refreshTimer.stop()
        if (!root.provider || !root.scannerSupported
                || typeof root.provider.setScannerEnabled !== "function")
            return false
        if (enabled && (!root.available || !root.enabled)) return false
        return root.provider.setScannerEnabled(enabled)
    }
    // Quickshell does not expose a one-shot scan request; toggling the scanner
    // off and on is the documented way to repopulate the list.
    function refreshScan(): bool {
        if (!root.available || !root.enabled || !root.provider
                || !root.scannerSupported
                || typeof root.provider.setScannerEnabled !== "function")
            return false
        root.provider.setScannerEnabled(false)
        root.refreshTimer.restart()
        return true
    }
    function isSecure(network): bool {
        return root.provider && typeof root.provider.isSecure === "function"
            ? root.provider.isSecure(network) : false
    }
    function securityName(network): string {
        return root.provider && typeof root.provider.securityName === "function"
            ? root.provider.securityName(network) : ""
    }
    function strengthIcon(value: real): string {
        if (!Number.isFinite(value) || value < 0) return "network-wireless"
        const strength = Math.max(0, Math.min(1, value)) * 100
        const level = strength === 0 ? 0 : strength < 20 ? 20 : strength < 40 ? 40
            : strength < 60 ? 60 : strength < 80 ? 80 : 100
        return "network-wireless-" + level
    }
    function signalIcon(network): string {
        return root.strengthIcon(network ? Number(network.signalStrength) : -1)
    }
    function networkStatus(network): string {
        if (!network) return ""
        if (network.connected === true) return qsTr("Connected")
        if (root.isConnectingNetwork(network)) return qsTr("Connecting")
        if (network.known === true) return qsTr("Saved")
        return ""
    }
    // The setter is rate-limited by NetworkManager; a short delay avoids the
    // scanner seeing the same timestamp as the stop request.
    readonly property Timer refreshTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            if (root.available && root.enabled && root.provider)
                root.provider.setScannerEnabled(true)
        }
    }
}
