// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Coordinates Wi-Fi, Bluetooth, and optional WWAN radios into one Airplane
// Mode switch. Remembers which radios were enabled before engaging Airplane
// Mode so disabling it restores the previous radio state cleanly.
QtObject {
    id: root
    property var network: null
    property var bluetooth: null

    property bool rememberedWifi: true
    property bool rememberedBluetooth: false
    property bool rememberedWwan: false
    property bool hasSnapshot: false
    property bool restoreRequested: false
    property var requestTarget: null

    readonly property bool wifiAvailable: !!(root.network && root.network.available)
    readonly property bool bluetoothAvailable: !!(root.bluetooth && root.bluetooth.available)
    readonly property bool wwanAvailable: !!(root.network && root.network.wwanHardwareEnabled)
    readonly property bool available: root.wifiAvailable || root.bluetoothAvailable || root.wwanAvailable
    readonly property bool providerPending: !!(root.network && (root.network.pending || root.network.hotspotBusy))
        || !!(root.bluetooth && root.bluetooth.pending)
    readonly property bool pending: root.providerPending || root.requestTarget !== null

    readonly property bool wifiOn: root.wifiAvailable && root.network.enabled === true
    readonly property bool bluetoothOn: root.bluetoothAvailable && root.bluetooth.powered === true
    readonly property bool wwanOn: root.wwanAvailable && root.network.wwanEnabled === true

    readonly property bool active: root.available
        && !root.wifiOn && !root.bluetoothOn && !root.wwanOn
    readonly property bool airplaneConfirmed: root.active && !root.providerPending
        && !(root.network && root.network.hotspotActive)
    readonly property bool restoreConfirmed: root.available && !root.providerPending
        && (!root.rememberedWifi || root.wifiOn)
        && (!root.rememberedBluetooth || root.bluetoothOn)
        && (!root.rememberedWwan || root.wwanOn)

    onAirplaneConfirmedChanged: if (root.airplaneConfirmed && root.requestTarget === true)
        root.requestTarget = null
    onRestoreConfirmedChanged: root.finishRestore()

    function finishRestore(): void {
        if (!root.restoreRequested || !root.restoreConfirmed) return
        root.restoreRequested = false
        root.hasSnapshot = false
        if (root.requestTarget === false) root.requestTarget = null
    }

    // WWAN has readback but no pending flag. Bound the wait without dropping
    // the restore intent if a provider rejects the write or disappears.
    readonly property Timer confirmationTimer: Timer {
        interval: 5000
        running: root.requestTarget !== null
        onTriggered: root.requestTarget = null
    }

    readonly property bool actionEnabled: root.available && !root.pending
    readonly property string iconName: root.active
        ? "network-flightmode-on-symbolic"
        : "network-flightmode-off-symbolic"
    readonly property string statusText: !root.available
        ? qsTr("Unavailable")
        : root.pending ? qsTr("Applying…")
        : root.active ? qsTr("Airplane mode on") : qsTr("Airplane mode off")

    function setEnabled(enabled: bool): bool {
        if (!root.actionEnabled) return false
        if (enabled) {
            root.restoreRequested = false
            if (root.airplaneConfirmed) return true
            return root.disableRadios()
        }
        return root.restoreRadios()
    }

    function disableRadios(): bool {
        const existingSnapshot = root.hasSnapshot
        if (!existingSnapshot) {
            root.rememberedWifi = root.wifiOn
            root.rememberedBluetooth = root.bluetoothOn
            root.rememberedWwan = root.wwanOn
            root.hasSnapshot = true
        }
        const requests = []
        if (root.network && root.network.hotspotActive)
            requests.push(typeof root.network.stopHotspot === "function" && root.network.stopHotspot())
        if (root.wifiOn)
            requests.push(root.network.hardwareEnabled && typeof root.network.setEnabled === "function"
                && root.network.setEnabled(false))
        if (root.bluetoothOn)
            requests.push(!root.bluetooth.blocked && typeof root.bluetooth.setPowered === "function"
                && root.bluetooth.setPowered(false))
        let wwanAccepted = false
        if (root.wwanOn) {
            wwanAccepted = typeof root.network.setWwanEnabled === "function" && root.network.setWwanEnabled(false)
            requests.push(wwanAccepted)
        }

        const accepted = requests.every(result => result)
        if ((accepted && !root.airplaneConfirmed) || (wwanAccepted && root.wwanOn))
            root.requestTarget = true
        if (!existingSnapshot && !requests.some(result => result))
            root.hasSnapshot = false
        return accepted
    }

    function restoreRadios(): bool {
        if (!root.hasSnapshot) {
            root.rememberedWifi = root.wifiAvailable
            root.rememberedBluetooth = false
            root.rememberedWwan = false
            root.hasSnapshot = true
        }
        root.restoreRequested = true
        if (root.restoreConfirmed) {
            root.finishRestore()
            return true
        }
        const requests = []
        if (root.rememberedWifi && !root.wifiOn)
            requests.push(root.wifiAvailable && root.network.hardwareEnabled
                && typeof root.network.setEnabled === "function" && root.network.setEnabled(true))
        if (root.rememberedBluetooth && !root.bluetoothOn)
            requests.push(root.bluetoothAvailable && !root.bluetooth.blocked
                && typeof root.bluetooth.setPowered === "function" && root.bluetooth.setPowered(true))
        let wwanAccepted = false
        if (root.rememberedWwan && !root.wwanOn) {
            wwanAccepted = root.wwanAvailable && typeof root.network.setWwanEnabled === "function"
                && root.network.setWwanEnabled(true)
            requests.push(wwanAccepted)
        }

        const accepted = requests.every(result => result)
        if (root.restoreRequested && (accepted || (wwanAccepted && !root.wwanOn)))
            root.requestTarget = false
        return accepted
    }

    function toggle(): bool {
        return root.setEnabled(!root.active && !root.restoreRequested)
    }
}
