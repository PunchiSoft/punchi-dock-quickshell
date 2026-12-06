// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Bluetooth adapter and device control facade. Tracks confirmed adapter power,
// bounded discovery, device categorization, and connect/disconnect/pair/forget intents.
QtObject {
    id: root
    property var provider: null
    readonly property var rawDevices: root.provider ? root.provider.devices || [] : []
    readonly property var devices: {
        const list = []
        for (let i = 0; i < root.rawDevices.length; ++i) {
            if (root.rawDevices[i]) list.push(root.rawDevices[i])
        }
        list.sort((a, b) => {
            const rank = dev => dev.connected === true ? 0 : (dev.paired === true ? 1 : 2)
            const ra = rank(a)
            const rb = rank(b)
            if (ra !== rb) return ra - rb
            const an = String(a.name || a.address || "")
            const bn = String(b.name || b.address || "")
            return an.localeCompare(bn)
        })
        return list
    }
    property bool pending: false
    property bool requestedValue: false
    property string errorCode: ""
    property var pendingDevice: null
    property string pendingDeviceAction: ""
    property string deviceError: ""
    property string deviceErrorName: ""
    readonly property bool available: root.provider !== null
        && root.provider.available === true
    readonly property bool blocked: root.available && root.provider.blocked === true
    readonly property bool powered: root.available && root.provider.powered === true
    readonly property bool discovering: root.available && root.powered && !root.blocked
        && root.provider.discovering === true
    readonly property bool discoverySupported: root.provider !== null
        && typeof root.provider.setDiscovering === "function"
    readonly property bool deviceActionsSupported: root.provider !== null
        && (typeof root.provider.connectDevice === "function"
            || typeof root.provider.pairDevice === "function")
    readonly property int adapterCount: root.provider !== null
        ? Number(root.provider.adapterCount || 0) : 0
    readonly property string adapterName: root.provider !== null
        ? String(root.provider.adapterName || "") : ""
    readonly property bool actionEnabled: root.available && !root.blocked && !root.pending
    readonly property string statusText: {
        if (!root.available) return qsTr("No adapter")
        if (root.blocked) return qsTr("Blocked")
        if (root.pending) return qsTr("Applying")
        if (root.errorCode.length > 0) return qsTr("Not confirmed")
        if (!root.powered) return qsTr("Off")
        if (root.discovering) return qsTr("Discovering…")
        return root.adapterName.length > 0 ? root.adapterName : qsTr("On")
    }
    readonly property bool connected: root.devices.some(device => device && device.connected === true)
    readonly property string iconName: !root.available || !root.powered || root.blocked
        ? "network-bluetooth-inactive" : root.connected
        ? "network-bluetooth-activated" : "network-bluetooth"
    signal changed()

    readonly property Connections providerChanges: Connections {
        target: root.provider
        ignoreUnknownSignals: true
        function onChanged() {
            if (root.pending && root.provider.powered === root.requestedValue)
                root.finish(true, "")
            root.evaluatePendingDevice()
            root.changed()
        }
    }
    readonly property Timer confirmationTimer: Timer {
        interval: 20000
        repeat: false
        onTriggered: if (root.pending) root.finish(false, "timeout")
    }
    readonly property Timer deviceTimer: Timer {
        interval: 25000
        repeat: false
        onTriggered: {
            if (root.pendingDevice)
                root.finishDevice(false, "timeout")
        }
    }

    function finish(success: bool, error: string): void {
        root.pending = false
        root.errorCode = success ? "" : error
        root.confirmationTimer.stop()
    }
    function clearDeviceError(): void {
        root.deviceError = ""
        root.deviceErrorName = ""
    }
    function finishDevice(success: bool, error: string): void {
        const name = root.pendingDevice
            ? String(root.pendingDevice.name || root.pendingDevice.address || "") : ""
        root.pendingDevice = null
        root.pendingDeviceAction = ""
        root.deviceTimer.stop()
        if (success) {
            root.clearDeviceError()
        } else {
            root.deviceError = error
            root.deviceErrorName = name
        }
    }
    function evaluatePendingDevice(): void {
        const dev = root.pendingDevice
        if (!dev) return
        if (!root.available || !root.powered || root.blocked) {
            root.finishDevice(false, "unavailable")
            return
        }
        if (root.pendingDeviceAction === "connect" && dev.connected === true)
            root.finishDevice(true, "")
        else if (root.pendingDeviceAction === "disconnect" && dev.connected !== true)
            root.finishDevice(true, "")
        else if (root.pendingDeviceAction === "pair" && dev.paired === true)
            root.finishDevice(true, "")
        else if (root.pendingDeviceAction === "forget" && root.devices.indexOf(dev) === -1)
            root.finishDevice(true, "")
    }

    function setPowered(powered: bool): bool {
        if (!root.actionEnabled) return false
        if (root.provider.powered === powered) return true
        root.requestedValue = powered
        root.pending = true
        root.errorCode = ""
        if (!root.provider.setPowered(powered)) {
            root.finish(false, "unavailable")
            return false
        }
        root.confirmationTimer.restart()
        return true
    }
    function setDiscovering(enabled: bool): bool {
        if (!root.discoverySupported) return false
        if (enabled && (!root.available || !root.powered || root.blocked)) return false
        return root.provider.setDiscovering(enabled)
    }
    function deviceIcon(device): string {
        if (!device) return "bluetooth"
        if (root.provider && typeof root.provider.deviceIconName === "function")
            return String(root.provider.deviceIconName(device) || "bluetooth")
        return String(device.icon || "").trim().length > 0 ? String(device.icon) : "bluetooth"
    }
    function deviceBatteryText(device): string {
        if (!device || device.batteryAvailable !== true) return ""
        const val = Number(device.battery)
        if (!Number.isFinite(val) || val < 0) return ""
        const pct = val <= 1.0 ? Math.round(val * 100) : Math.round(val)
        return qsTr("%1%").arg(Math.max(0, Math.min(100, pct)))
    }
    function isDeviceBusy(device): bool {
        if (!device) return false
        if (device === root.pendingDevice) return true
        if (device.pairing === true) return true
        if (root.provider && typeof root.provider.deviceBusy === "function")
            return root.provider.deviceBusy(device)
        return false
    }
    function deviceStateText(device): string {
        if (!device) return ""
        if (device.pairing === true) return qsTr("Pairing…")
        if (device === root.pendingDevice) {
            if (root.pendingDeviceAction === "connect") return qsTr("Connecting…")
            if (root.pendingDeviceAction === "disconnect") return qsTr("Disconnecting…")
            if (root.pendingDeviceAction === "pair") return qsTr("Pairing…")
        }
        if (device.connected === true) {
            const bat = root.deviceBatteryText(device)
            return bat.length > 0 ? qsTr("Connected · %1").arg(bat) : qsTr("Connected")
        }
        if (device.paired === true) return qsTr("Paired")
        return qsTr("Available")
    }
    function invokeProviderOrDevice(device, providerMethod: string, deviceMethod: string): bool {
        if (root.provider && typeof root.provider[providerMethod] === "function")
            return root.provider[providerMethod](device) === true
        if (device && typeof device[deviceMethod] === "function") {
            device[deviceMethod]()
            return true
        }
        return false
    }
    function startDeviceAction(action: string, device, providerMethod: string,
            deviceMethod: string, requiresPowered: bool): bool {
        if (!root.available || !device) return false
        if (requiresPowered && (!root.powered || root.blocked)) return false
        root.clearDeviceError()
        root.pendingDevice = device
        root.pendingDeviceAction = action
        if (!root.invokeProviderOrDevice(device, providerMethod, deviceMethod)) {
            root.finishDevice(false, "unavailable")
            return false
        }
        root.deviceTimer.restart()
        root.evaluatePendingDevice()
        return true
    }
    function connectDevice(device): bool {
        return root.startDeviceAction("connect", device, "connectDevice", "connect", true)
    }
    function disconnectDevice(device): bool {
        return root.startDeviceAction("disconnect", device, "disconnectDevice", "disconnect", false)
    }
    function pairDevice(device): bool {
        return root.startDeviceAction("pair", device, "pairDevice", "pair", true)
    }
    function cancelPairDevice(device): bool {
        if (!device) return false
        const ok = root.invokeProviderOrDevice(device, "cancelPairDevice", "cancelPair")
        if (root.pendingDevice === device) {
            root.pendingDevice = null
            root.pendingDeviceAction = ""
            root.deviceTimer.stop()
        }
        return ok
    }
    function forgetDevice(device): bool {
        return root.startDeviceAction("forget", device, "forgetDevice", "forget", false)
    }
}
