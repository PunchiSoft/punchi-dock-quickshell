// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Services.Pipewire

// Default audio sink of the running PipeWire session. Quickshell already owns
// the PipeWire client, default-sink metadata and the node audio interface, so
// this adapter only names the contract the audio control consumes.
QtObject {
    id: root
    property bool active: false
    // Bind the node's audio interface before anyone reads it.
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property PwObjectTracker tracker: PwObjectTracker {
        objects: {
            if (!root.active) return []
            const result = []
            for (const node of root.nodeModel.values) {
                if (!node || !node.isSink || node.isStream) continue
                const lower = String(node.name || "").toLowerCase()
                if (node === root.sink || (!lower.startsWith("punchi.") && lower !== "auto_null"))
                    result.push(node)
            }
            return result
        }
    }
    readonly property bool available: root.active && Pipewire.ready
    readonly property bool ready: root.available && root.sink !== null
        && root.sink.ready && root.sink.audio !== null
    // Node names include virtual external EQ sinks (EasyEffects/JamesDSP) so
    // PunchiSound can detect conflicts, while `physicalSinks` excludes virtual
    // and DSP nodes for user-facing output selection.
    readonly property ObjectModel nodeModel: Pipewire.nodes
    readonly property var playbackNodeNames: {
        if (!root.available) return []
        const nodes = root.nodeModel.values
        const names = []
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i]
            if (node && node.isSink && !node.isStream && node.name) names.push(node.name)
        }
        return names
    }
    readonly property var physicalSinks: {
        if (!root.available) return []
        const nodes = root.nodeModel.values
        const out = []
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i]
            if (!node || !node.isSink || node.isStream || !node.name) continue
            const lower = String(node.name).toLowerCase()
            const props = node.properties || ({})
            if (lower.startsWith("punchi.") || lower === "auto_null"
                || String(props["node.virtual"] || "").toLowerCase() === "true"
                || String(props["media.role"] || "").toUpperCase() === "DSP") continue
            out.push({
                nodeId: String(node.id),
                name: String(node.name),
                nodeDescription: String(node.description || ""),
                description: String(node.description || node.nickname || node.name),
                deviceId: String(props["device.id"] || ""),
                profileDevice: String(props["card.profile.device"] || ""),
                channels: Number(props["audio.channels"] || 2),
                properties: props
            })
        }
        return out
    }
    function setDefaultSinkByName(targetName: string): bool {
        if (!root.available || !targetName) return false
        const nodes = root.nodeModel.values
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i]
            if (node && node.isSink && !node.isStream && String(node.name || "") === targetName) {
                Pipewire.preferredDefaultAudioSink = node
                return true
            }
        }
        return false
    }
    readonly property string nodeId: root.ready ? String(root.sink.id) : ""
    readonly property string nodeName: root.ready ? String(root.sink.name || "") : ""
    readonly property string description: root.ready
        ? String(root.sink.description || root.sink.nickname || root.sink.name || "") : ""
    readonly property real volume: root.ready ? Number(root.sink.audio.volume) : 0
    readonly property bool muted: root.ready ? root.sink.audio.muted === true : false
    readonly property var nodeProperties: root.ready && root.sink.properties ? root.sink.properties : ({})
    readonly property int channelCount: {
        if (!root.ready) return 0
        const ch = Number(root.nodeProperties["audio.channels"] || 0)
        if (ch > 0) return ch
        return root.sink.audio && root.sink.audio.volumes ? root.sink.audio.volumes.length : 2
    }
    readonly property string profileName: String(
        root.nodeProperties["api.bluez5.profile"]
        || root.nodeProperties["device.profile.name"]
        || root.nodeProperties["device.profile.description"]
        || "")
    readonly property string portName: String(
        root.nodeProperties["device.route.name"]
        || "")
    readonly property string formFactor: String(root.nodeProperties["device.form-factor"] || "").toLowerCase()
    readonly property string deviceIconName: String(root.nodeProperties["device.icon-name"] || "")
    signal changed()

    function setVolume(value: real): bool {
        if (!root.ready) return false
        root.sink.audio.volume = Math.max(0, Number(value))
        return true
    }
    function setMuted(muted: bool): bool {
        if (!root.ready) return false
        root.sink.audio.muted = muted
        return true
    }
    readonly property Connections pipewireChanges: Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { root.changed() }
        function onReadyChanged() { root.changed() }
    }
    readonly property Connections sinkChanges: Connections {
        target: root.ready ? root.sink.audio : null
        function onVolumesChanged() { root.changed() }
        function onMutedChanged() { root.changed() }
    }
    onSinkChanged: root.changed()
}
