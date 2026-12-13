// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell.Bluetooth

// Bluetooth adapters through Quickshell's BlueZ provider. The provider exposes
// adapter presence, power, Blocked state, discovery, and device connect/pair actions,
// while KDE/BlueDevil remains owner of PIN confirmation dialogs.
QtObject {
    id: root
    property bool active: false
    readonly property var adapterList: {
        // qmllint disable missing-property
        const model = Bluetooth.adapters
        return model && model.values ? model.values : []
        // qmllint enable missing-property
    }
    readonly property int adapterCount: root.adapterList.length
    readonly property var providerAdapter: Bluetooth.defaultAdapter
    readonly property var adapter: root.providerAdapter !== null
        ? root.providerAdapter : (root.adapterList.length > 0 ? root.adapterList[0] : null)
    readonly property bool available: root.active && root.adapterCount > 0
    readonly property string adapterName: root.adapter
        ? String(root.adapter.name || root.adapter.adapterId || "") : ""
    readonly property bool powered: root.adapter ? root.adapter.enabled === true : false
    readonly property bool blocked: root.adapter
        ? root.adapter.state === BluetoothAdapterState.Blocked : false
    readonly property bool discovering: root.ready && root.powered && !root.blocked
        && root.adapter.discovering === true
    readonly property var devices: root.ready && root.powered && !root.blocked
        ? root.adapter.devices.values : []
    signal changed()

    function setPowered(powered: bool): bool {
        if (!root.ready || !root.adapter) return false
        if (root.blocked && powered) return false
        if (!powered && root.adapter.discovering === true)
            root.adapter.discovering = false
        root.adapter.enabled = powered
        return true
    }
    function setDiscovering(enabled: bool): bool {
        if (!root.ready || !root.adapter) return false
        if (enabled && (!root.powered || root.blocked)) return false
        if (root.adapter.discovering === enabled) return true
        root.adapter.discovering = enabled
        root.changed()
        return true
    }
    function deviceBusy(device): bool {
        if (!device) return false
        return device.pairing === true
            || device.state === BluetoothDeviceState.Connecting
            || device.state === BluetoothDeviceState.Disconnecting
    }
    function deviceIconName(device): string {
        if (!device) return "bluetooth"
        const raw = String(device.icon || "").trim().toLowerCase()
        if (raw.length === 0) return "bluetooth"
        if (raw.indexOf("headphone") >= 0) return "audio-headphones"
        if (raw.indexOf("headset") >= 0) return "audio-headset"
        if (raw.indexOf("audio") >= 0 || raw.indexOf("speaker") >= 0) return "audio-speakers"
        if (raw.indexOf("keyboard") >= 0) return "input-keyboard"
        if (raw.indexOf("mouse") >= 0 || raw.indexOf("touchpad") >= 0) return "input-mouse"
        if (raw.indexOf("gaming") >= 0 || raw.indexOf("gamepad") >= 0) return "input-gaming"
        if (raw.indexOf("phone") >= 0) return "phone"
        if (raw.indexOf("computer") >= 0) return "computer"
        return raw
    }
    function connectDevice(device): bool {
        if (!root.ready || !root.powered || root.blocked || !device || typeof device.connect !== "function")
            return false
        device.connect()
        root.changed()
        return true
    }
    function disconnectDevice(device): bool {
        if (!root.ready || !device || typeof device.disconnect !== "function") return false
        device.disconnect()
        root.changed()
        return true
    }
    function pairDevice(device): bool {
        if (!root.ready || !root.powered || root.blocked || !device || typeof device.pair !== "function")
            return false
        device.pair()
        root.changed()
        return true
    }
    function cancelPairDevice(device): bool {
        if (!root.ready || !device || typeof device.cancelPair !== "function") return false
        device.cancelPair()
        root.changed()
        return true
    }
    function forgetDevice(device): bool {
        if (!root.ready || !device || typeof device.forget !== "function") return false
        device.forget()
        root.changed()
        return true
    }

    readonly property bool ready: root.available && root.adapter !== null
    readonly property Connections adapterChanges: Connections {
        target: root.adapter
        function onEnabledChanged() { root.changed() }
        function onStateChanged() { root.changed() }
        function onNameChanged() { root.changed() }
        function onDiscoveringChanged() { root.changed() }
    }
    readonly property Connections deviceListChanges: Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() { root.changed() }
    }
    readonly property Connections bluezChanges: Connections {
        target: Bluetooth
        function onDefaultAdapterChanged() { root.changed() }
    }
    onActiveChanged: if (!root.active && root.adapter && root.adapter.discovering === true) {
        root.adapter.discovering = false
    }
}
