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

    readonly property bool wifiAvailable: !!(root.network && root.network.available)
    readonly property bool bluetoothAvailable: !!(root.bluetooth && root.bluetooth.available)
    readonly property bool wwanAvailable: !!(root.network && root.network.wwanHardwareEnabled)
    readonly property bool available: root.wifiAvailable || root.bluetoothAvailable || root.wwanAvailable
    readonly property bool pending: !!(root.network && (root.network.pending || root.network.hotspotBusy))
        || !!(root.bluetooth && root.bluetooth.pending)

    readonly property bool wifiOn: root.wifiAvailable && root.network.enabled === true
    readonly property bool bluetoothOn: root.bluetoothAvailable && root.bluetooth.powered === true
    readonly property bool wwanOn: root.wwanAvailable && root.network.wwanEnabled === true

    readonly property bool active: root.available
        && !root.wifiOn && !root.bluetoothOn && !root.wwanOn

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
            if (root.active) return true
            root.rememberedWifi = root.wifiOn
            root.rememberedBluetooth = root.bluetoothOn
            root.rememberedWwan = root.wwanOn
            root.hasSnapshot = true

            if (root.network && root.network.hotspotActive
                    && typeof root.network.stopHotspot === "function") {
                root.network.stopHotspot()
            }
            if (root.wifiOn && root.network.hardwareEnabled
                    && typeof root.network.setEnabled === "function") {
                root.network.setEnabled(false)
            }
            if (root.bluetoothOn && !root.bluetooth.blocked
                    && typeof root.bluetooth.setPowered === "function") {
                root.bluetooth.setPowered(false)
            }
            if (root.wwanOn && typeof root.network.setWwanEnabled === "function") {
                root.network.setWwanEnabled(false)
            }
            return true
        }

        const restoreWifi = root.hasSnapshot ? root.rememberedWifi : root.wifiAvailable
        const restoreBt = root.hasSnapshot ? root.rememberedBluetooth : false
        const restoreWwan = root.hasSnapshot ? root.rememberedWwan : false
        const fallbackWifi = !restoreWifi && !restoreBt && !restoreWwan && root.wifiAvailable
        root.hasSnapshot = false

        if ((restoreWifi || fallbackWifi) && root.wifiAvailable && root.network.hardwareEnabled
                && !root.network.enabled && typeof root.network.setEnabled === "function") {
            root.network.setEnabled(true)
        }
        if (restoreBt && root.bluetoothAvailable && !root.bluetooth.blocked
                && !root.bluetooth.powered && typeof root.bluetooth.setPowered === "function") {
            root.bluetooth.setPowered(true)
        }
        if (restoreWwan && root.wwanAvailable && !root.network.wwanEnabled
                && typeof root.network.setWwanEnabled === "function") {
            root.network.setWwanEnabled(true)
        }
        return true
    }

    function toggle(): bool {
        return root.setEnabled(!root.active)
    }
}
