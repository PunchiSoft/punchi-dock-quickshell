// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import "../config/PunchiAudioOutputPolicy.js" as OutputPolicy
import "PunchiNativeLists.js" as NativeLists

// Reactive physical output inventory and confirmed default-sink switching for
// the Dashboard Media audio output selector.
QtObject {
    id: root
    property var deviceObserver: null
    property var audioProvider: null
    property var bluetooth: null

    function cleanNodeDescription(value): string {
        return String(value || "").replace(/[\u0000-\u001f\u007f]/g, "").trim().slice(0, 160)
    }

    function batteryFor(name: string): int {
        if (!root.bluetooth || !name.startsWith("bluez_card.")) return -1
        const address = name.slice(11).replace(/_/g, ":").toLowerCase()
        for (const device of root.bluetooth.devices) {
            if (!device || !device.connected || !device.batteryAvailable
                || String(device.address).toLowerCase() !== address) continue
            const v = Number(device.battery)
            if (Number.isFinite(v) && v >= 0 && v <= 100) return Math.round(v <= 1 ? v * 100 : v)
        }
        return -1
    }

    readonly property bool observerAvailable: !!(root.deviceObserver && root.deviceObserver.available === true)
    readonly property bool audioAvailable: !!(root.audioProvider && root.audioProvider.available === true)
    readonly property bool available: root.observerAvailable || root.audioAvailable
    readonly property var generation: root.observerAvailable ? root.deviceObserver.generation : 0
    readonly property string defaultSinkName: {
        if (root.observerAvailable && root.deviceObserver.defaultSinkName)
            return String(root.deviceObserver.defaultSinkName)
        return root.audioProvider && root.audioProvider.ready
            ? String(root.audioProvider.nodeName || "") : ""
    }

    // Reconciled list of physical output endpoints (virtual/DSP/mic excluded).
    readonly property var outputs: root.inventory
    readonly property var inventory: {
        const result = []
        const sinks = root.audioProvider ? NativeLists.toArray(root.audioProvider.physicalSinks) : []
        const sinkByDev = {}
        for (let i = 0; i < sinks.length; ++i) {
            const s = sinks[i]
            if (!s || OutputPolicy.isVirtualOrDspNode(s.name, s.properties)) continue
            if (s.deviceId) {
                if (!sinkByDev[s.deviceId]) sinkByDev[s.deviceId] = []
                sinkByDev[s.deviceId].push(s)
            }
        }

        const obsRoutes = root.observerAvailable ? NativeLists.toArray(root.deviceObserver.routes) : []
        if (root.observerAvailable) {
            for (let i = 0; i < obsRoutes.length; ++i) {
                const r = obsRoutes[i]
                if (!r || !r.id) continue
                const devKey = String(r.deviceId || "")
                const devSinks = sinkByDev[devKey] || []
                const ids = NativeLists.toArray(r.profileDevices)
                const matches = ids.length ? devSinks.filter(sink =>
                    sink.profileDevice !== "" && ids.includes(Number(sink.profileDevice))) : devSinks
                // A profile index may be shared by multiple nodes during a reconnect.
                // Never choose by discovery order or coerce a missing index to zero.
                const matchedSink = matches.length === 1 ? matches[0] : null
                const sinkName = matchedSink ? String(matchedSink.name || "") : ""
                const nodeDescription = matchedSink
                    ? root.cleanNodeDescription(matchedSink.nodeDescription) : ""
                const isDefaultSink = sinkName.length > 0 && sinkName === root.defaultSinkName
                // Built-in speakers often lack jack detection; an active port on
                // one matched sink is selectable manually.
                const manualOnly = r.availability === "unknown" && r.transport === "speaker"
                    && r.active === true && !r.ambiguous && !!sinkName
                const usable = r.available === true || manualOnly
                const isActive = isDefaultSink && r.active === true && usable
                    && root.audioProvider.nodeName === sinkName
                const isBluetoothHf = r.transport === "bluetooth" && r.handsFree === true
                result.push({
                    id: String(r.id),
                    deviceName: String(r.deviceName || ""),
                    portName: String(r.routeName || ""),
                    portType: String(r.portType || ""),
                    sinkName: sinkName,
                    nodeDescription: nodeDescription,
                    friendlyName: String(r.friendlyName || r.deviceDescription || r.routeName || ""),
                    connector: String(r.connector || ""),
                    transport: String(r.transport || "unknown"),
                    handsFree: isBluetoothHf,
                    transportLabel: r.transport === "speaker"
                        ? qsTr("Built-in")
                        : (isBluetoothHf
                            ? qsTr("Bluetooth · Hands-free")
                            : OutputPolicy.transportLabel(r.transport)),
                    iconName: isBluetoothHf
                        ? "audio-headset"
                        : OutputPolicy.iconNameForTransport(r.transport, false, 70, r.iconName),
                    available: usable,
                    manualOnly: manualOnly,
                    active: isActive,
                    routeActive: r.active === true,
                    isDefaultSink: isDefaultSink,
                    battery: root.batteryFor(String(r.deviceName || "")),
                    ambiguous: r.ambiguous === true || sinkName.length === 0
                })
            }
            return result
        }

        // Fallback when Device/Route observer is unavailable (e.g. headless/no-PW test doubles).
        for (let i = 0; i < sinks.length; ++i) {
            const s = sinks[i]
            if (!s || OutputPolicy.isVirtualOrDspNode(s.name, s.properties)) continue
            const isDef = String(s.name) === root.defaultSinkName
            const props = s.properties || ({})
            const portName = String(props["device.route.name"] || "")
            const ff = String(props["device.form-factor"] || "").toLowerCase()
            const iconHint = String(props["device.icon-name"] || "")
            const transport = ff.indexOf("headphone") >= 0 || ff.indexOf("headset") >= 0 ? "jack"
                : String(s.name).indexOf("bluez_") === 0 ? "bluetooth"
                : String(s.name).indexOf("hdmi") >= 0 ? "hdmi"
                : String(s.name).indexOf(".usb-") >= 0 ? "usb" : "speaker"
            result.push({
                id: portName ? (s.name + "::" + portName) : String(s.name),
                deviceName: String(s.name),
                portName: portName,
                portType: ff,
                sinkName: String(s.name),
                nodeDescription: root.cleanNodeDescription(s.nodeDescription),
                friendlyName: String(s.description || s.name),
                connector: OutputPolicy.transportLabel(transport),
                transport: transport,
                handsFree: false,
                transportLabel: OutputPolicy.transportLabel(transport),
                iconName: OutputPolicy.iconNameForTransport(transport, false, 70, iconHint),
                available: true,
                manualOnly: false,
                active: isDef,
                routeActive: true,
                isDefaultSink: isDef,
                battery: -1,
                ambiguous: true
            })
        }
        return result
    }

    readonly property var activeOutput: {
        const list = root.outputs
        for (let i = 0; i < list.length; ++i)
            if (list[i] && list[i].active === true) return list[i]
        return null
    }
    readonly property string activeId: root.activeOutput ? String(root.activeOutput.id || "") : ""
    readonly property string activeFriendlyName: root.activeOutput
        ? String(root.activeOutput.friendlyName || "")
        : (root.audioProvider && root.audioProvider.ready ? String(root.audioProvider.description || "") : "")
    readonly property string activeTransport: root.activeOutput ? String(root.activeOutput.transport || "unknown") : "unknown"
    readonly property string activeTransportLabel: root.activeOutput
        ? String(root.activeOutput.transportLabel || OutputPolicy.transportLabel(root.activeTransport))
        : OutputPolicy.transportLabel(root.activeTransport)

    // Bounded single pending switch request with generation guard and timeout.
    property bool requestPending: false
    property string pendingTargetId: ""
    property string pendingTargetSink: ""
    property var pendingGeneration: 0
    property string pendingOrigin: ""
    property string phase: ""
    property string lastStatus: "idle" // idle | pending | confirmed | failed | cancelled
    property string lastError: ""

    signal outputSwitchConfirmed(string outputId, string sinkName)
    signal outputSwitchFailed(string outputId, string reason)

    readonly property Timer requestTimeout: Timer {
        interval: 2500
        repeat: false
        running: root.requestPending
        onTriggered: {
            if (!root.requestPending) return
            root.fail(root.pendingTargetId, "timeout")
        }
    }

    function cancelPending(reason: string): void {
        if (!root.requestPending) return
        root.phase = ""
        root.requestPending = false
        root.pendingTargetId = ""
        root.pendingTargetSink = ""
        root.lastStatus = "cancelled"
        root.lastError = String(reason || "cancelled")
    }

    function findOutput(outputId: string): var {
        const list = root.outputs
        for (let i = 0; i < list.length; ++i)
            if (list[i] && list[i].id === outputId) return list[i]
        return null
    }

    function fail(id: string, reason: string): bool {
        root.requestPending = false
        root.phase = ""
        root.lastStatus = "failed"
        root.lastError = reason
        root.outputSwitchFailed(id, reason)
        return false
    }

    function selectOutput(outputId: string): bool {
        if (root.requestPending)
            root.cancelPending("superseded")
        const target = root.findOutput(outputId)
        if (!target || !target.available || !target.sinkName || !root.audioAvailable)
            return root.fail(outputId, "unavailable")
        // A sink preference cannot switch an internal port on the same card;
        // leave inactive sibling ports to KDE's sound settings.
        if (!target.routeActive && target.isDefaultSink)
            return root.fail(outputId, "port-requires-kde")
        if (target.active) return true
        if (typeof root.audioProvider.setDefaultSinkByName !== "function")
            return root.fail(outputId, "provider-missing")
        root.pendingOrigin = root.defaultSinkName
        root.pendingGeneration = root.generation
        root.pendingTargetId = target.id
        root.pendingTargetSink = target.sinkName
        root.phase = target.routeActive ? "prepare" : "waiting-route"
        root.lastStatus = "pending"
        root.lastError = ""
        root.requestPending = true
        root.requestTimeout.restart()
        root.reconcilePending()
        return root.requestPending || root.lastStatus === "confirmed"
    }

    function reconcilePending(): void {
        if (!root.requestPending) return
        const id = root.pendingTargetId
        const target = root.findOutput(id)
        if (root.generation !== root.pendingGeneration || !root.audioAvailable
            || !target || !target.available || target.sinkName !== root.pendingTargetSink) {
            root.cancelPending("device-removed")
            return
        }
        if (root.defaultSinkName !== root.pendingOrigin && root.defaultSinkName !== target.sinkName) {
            root.cancelPending("external-choice")
            return
        }
        if (!target.routeActive) {
            if (root.phase !== "waiting-route" || root.defaultSinkName !== root.pendingOrigin)
                root.cancelPending("port-changed")
            return
        }
        if (root.phase !== "routing") {
            if (root.defaultSinkName !== root.pendingOrigin) {
                root.cancelPending("external-choice")
                return
            }
            root.phase = "routing"
            if (!root.audioProvider.setDefaultSinkByName(target.sinkName)) {
                root.fail(id, "request-rejected")
                return
            }
        }
        if (root.requestPending && root.defaultSinkName === root.pendingTargetSink
                && root.audioProvider.nodeName === root.pendingTargetSink
                && root.activeId === id) {
            root.requestPending = false
            root.phase = ""
            root.lastStatus = "confirmed"
            root.outputSwitchConfirmed(id, root.pendingTargetSink)
        }
    }

    readonly property Connections providerEvents: Connections {
        target: root.audioProvider
        ignoreUnknownSignals: true
        function onNodeNameChanged() { Qt.callLater(root.reconcilePending) }
    }
    onDefaultSinkNameChanged: Qt.callLater(root.reconcilePending)
    onGenerationChanged: if (root.requestPending) root.cancelPending("provider-restart")
    onOutputsChanged: Qt.callLater(root.reconcilePending)
}
