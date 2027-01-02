// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtTest
import "../../config/PunchiAudioOutputPolicy.js" as OutputPolicy
import "../../services"
import "../../modules/topbar"

TestCase {
    id: tc
    name: "AudioOutputsExperience"
    when: windowShown
    width: 480
    height: 480
    visible: true

    Component { id: outputsComp; PunchiAudioOutputsService {} }
    Component { id: selectorComp; PunchiTopBarAudioOutputSelector {} }

    Component {
        id: fakeAudioComp
        QtObject {
            property bool available: true
            property bool ready: true
            property real volume: 0.75
            property bool muted: false
            property string nodeName: "sink-hdmi"
            property string description: "LG FULL HD"
            property var physicalSinks: [
                { nodeId: "58", name: "sink-hdmi", description: "LG FULL HD", deviceId: "44", profileDevice: 4, channels: 2, properties: {} },
                { nodeId: "56", name: "sink-analog", description: "Analog", deviceId: "45", profileDevice: 3, channels: 2, properties: {} }
            ]
            property var calls: []
            function setDefaultSinkByName(n: string): bool { calls = calls.concat(["switch:" + n]); return true }
        }
    }

    Component {
        id: fakeObsComp
        QtObject {
            property bool available: true
            property int generation: 1
            property string defaultSinkName: "sink-hdmi"
            property var routes: [
                {
                    id: "dev44::hdmi-0", deviceId: "44", deviceName: "dev44", routeName: "hdmi-0",
                    portType: "hdmi", transport: "hdmi", friendlyName: "LG FULL HD", connector: "HDMI 1",
                    available: true, active: true, ambiguous: false, handsFree: false
                }
            ]
        }
    }

    function test_virtualNodeFiltering() {
        verify(OutputPolicy.isVirtualOrDspNode("punchi.sound.dsp.abc.input", {}))
        verify(OutputPolicy.isVirtualOrDspNode("custom", { "node.virtual": "true" }))
        verify(OutputPolicy.isVirtualOrDspNode("custom", { "media.role": "DSP" }))
        verify(!OutputPolicy.isVirtualOrDspNode("alsa_output.pci", {}))
    }

    function test_bluetoothHandsFreeDistinction() {
        const audio = createTemporaryObject(fakeAudioComp, tc, {
            nodeName: "bluez_output.bt.1",
            physicalSinks: [
                { nodeId: "90", name: "bluez_output.bt.1", description: "BT Headset", deviceId: "71", profileDevice: 0, channels: 2, properties: {} }
            ]
        })
        const obs = createTemporaryObject(fakeObsComp, tc, {
            defaultSinkName: "bluez_output.bt.1",
            routes: [{
                id: "bt::hf", deviceId: "71", deviceName: "bluez_card.bt", routeName: "headphone-hf-output",
                portType: "headset", transport: "bluetooth", handsFree: true,
                friendlyName: "BT Headset", connector: "Handsfree",
                available: true, active: true, ambiguous: false
            }]
        })
        const svc = createTemporaryObject(outputsComp, tc, {
            deviceObserver: obs, audioProvider: audio
        })
        const entry = svc.findOutput("bt::hf")
        verify(entry !== null)
        compare(entry.handsFree, true)
        compare(entry.iconName, "audio-headset")
        compare(entry.transportLabel, "Bluetooth · Hands-free")
        compare(svc.activeTransportLabel, "Bluetooth · Hands-free")

        obs.routes = [Object.assign({}, obs.routes[0], {
            id: "bt::a2dp", routeName: "headphone-output", handsFree: false, connector: "Headphone"
        })]
        const a2dp = svc.findOutput("bt::a2dp")
        verify(a2dp !== null)
        compare(a2dp.handsFree, false)
        compare(a2dp.iconName, "audio-headphones")
        compare(a2dp.transportLabel, "Bluetooth")
    }

    function test_selectorBoundsAndFailureMessage() {
        const selector = createTemporaryObject(selectorComp, tc, {
            outputs: [
                { id: "a::1", friendlyName: "Monitor", connector: "HDMI 1", transportLabel: "HDMI", iconName: "video-display", available: true, battery: -1 },
                { id: "b::2", friendlyName: "Monitor", connector: "DP 1", transportLabel: "HDMI", iconName: "video-display", available: true, battery: -1 }
            ],
            activeId: "a::1"
        })
        verify(selector !== null)
        compare(selector.visibleOutputs.length, 2)
        const list = findChild(selector, "audioOutputList")
        const devices = selector.outputs.slice()
        for (let i = 0; i < 18; ++i)
            devices.push({ id: "usb" + i, friendlyName: "USB " + i, available: true })
        selector.outputs = devices
        compare(list.count, 20)
        compare(list.shown, 3)
        compare(list.Layout.preferredHeight, 3 * list.rowHeight + 2 * list.spacing)

        const message = findChild(selector, "audioOutputFailure")
        const settingsBtn = findChild(selector, "audioOutputOpenSettings")
        verify(message !== null && settingsBtn !== null)
        verify(!settingsBtn.visible)
        selector.failure = "request-rejected"
        verify(message.text.includes("switch outputs"))
        verify(settingsBtn.visible)
    }

    function test_outputTooltipUsesNodeDescriptionOnly() {
        const selector = createTemporaryObject(selectorComp, tc, {
            width: 420,
            outputs: [{
                id: "a::hp",
                friendlyName: "Auriculares",
                transportLabel: "3.5 mm",
                sinkName: "alsa_output.pci-0000_06_00.6.analog-stereo",
                deviceName: "alsa_card.pci-0000_06_00.6",
                nodeDescription: "Ryzen HD Audio Controller Estéreo analógico",
                available: true
            }],
            activeId: "a::hp"
        })
        const list = findChild(selector, "audioOutputList")
        verify(list !== null)
        tryVerify(() => list.count === 1 && list.itemAtIndex(0) !== null)
        const row = list.itemAtIndex(0)
        const tip = findChild(row, "audioOutputDescriptionTip")
        const title = findChild(row, "audioOutputOptionTitle")
        verify(tip !== null && title !== null)
        compare(title.text, "Auriculares")
        compare(tip.text, "Ryzen HD Audio Controller Estéreo analógico")
        verify(tip.text.indexOf("alsa_output") < 0)
        compare(tip.textFormat, Text.PlainText)

        const f = setupRoutes()
        f.audio.physicalSinks = [{
            nodeId: "58", name: "alsa_output.pci-0000_06_00.6.analog-stereo",
            description: "fallback",
            nodeDescription: "Ryzen HD Audio Controller\u0001 Estéreo analógico",
            deviceId: "44", profileDevice: 4, channels: 2, properties: {}
        }]
        const hdmi = f.svc.findOutput(f.hdmi.id)
        verify(hdmi !== null)
        compare(hdmi.friendlyName, "LG FULL HD")
        compare(hdmi.sinkName, "alsa_output.pci-0000_06_00.6.analog-stereo")
        compare(hdmi.nodeDescription, "Ryzen HD Audio Controller Estéreo analógico")
    }

    function setupRoutes() {
        const audio = createTemporaryObject(fakeAudioComp, tc)
        const obs = createTemporaryObject(fakeObsComp, tc)
        const svc = createTemporaryObject(outputsComp, tc, { deviceObserver: obs, audioProvider: audio })
        const hp = {
            id: "device::hp", deviceId: "45", routeName: "hp", transport: "jack", friendlyName: "Headphones",
            available: true, active: true
        }
        return { audio, obs, svc, hp, hdmi: obs.routes[0] }
    }

    function test_routeWaitsForBothProvidersAndPreservesVolume() {
        const f = setupRoutes()
        f.obs.routes = [f.hdmi, f.hp]
        verify(f.svc.selectOutput(f.hp.id))
        compare(f.svc.phase, "routing")
        compare(f.audio.calls, ["switch:sink-analog"])
        f.obs.defaultSinkName = "sink-analog"
        f.svc.reconcilePending()
        verify(f.svc.requestPending)
        f.audio.nodeName = "sink-analog"
        tryCompare(f.svc, "lastStatus", "confirmed")
        compare(f.audio.volume, 0.75)
    }

    function test_inactiveSiblingPortAndLostDevice() {
        const f = setupRoutes()
        f.obs.routes = [f.hdmi, Object.assign({}, f.hp, { deviceId: "44", active: false })]
        verify(!f.svc.selectOutput(f.hp.id))
        compare(f.svc.lastError, "port-requires-kde")
        compare(f.audio.calls, [])

        f.obs.routes = [f.hdmi, f.hp]
        verify(f.svc.selectOutput(f.hp.id))
        f.obs.routes = [f.hdmi]
        tryCompare(f.svc, "lastStatus", "cancelled")
        compare(f.svc.lastError, "device-removed")
    }

    function test_activeBuiltInSpeakersWithoutJackDetection() {
        const f = setupRoutes()
        const speaker = {
            id: "analog::speaker", deviceId: "45", routeName: "analog-output-speaker",
            friendlyName: "Speakers", transport: "speaker", available: false,
            availability: "unknown", active: true, ambiguous: false, profileDevices: [3]
        }
        const selector = createTemporaryObject(selectorComp, tc)
        selector.outputs = Qt.binding(() => f.svc.outputs)
        for (const change of [{ active: false }, { availability: "no" }, { ambiguous: true },
                { transport: "jack" }, { transport: "hdmi" }, { profileDevices: [7] }]) {
            f.obs.routes = [f.hdmi, Object.assign({}, speaker, change)]
            compare(selector.visibleOutputs.length, 1)
        }
        f.obs.routes = [f.hdmi, speaker]
        compare(selector.visibleOutputs.length, 2)
        compare(f.svc.activeId, f.hdmi.id)
        verify(f.svc.selectOutput(speaker.id))
        compare(f.audio.calls, ["switch:sink-analog"])
        f.obs.defaultSinkName = "sink-analog"
        f.audio.nodeName = "sink-analog"
        tryCompare(f.svc, "lastStatus", "confirmed")
        compare(f.svc.activeId, speaker.id)
        compare(f.svc.activeFriendlyName, "Speakers")
    }

    function test_duplicateProfileNeverChoosesFirstSink() {
        const f = setupRoutes()
        const duplicate = Object.assign({}, f.audio.physicalSinks[1], { name: "second-sink" })
        f.audio.physicalSinks = f.audio.physicalSinks.concat([duplicate])
        f.obs.routes = [f.hdmi, Object.assign({}, f.hp, { profileDevices: [3] })]
        verify(f.svc.findOutput(f.hp.id).ambiguous)
        verify(!f.svc.selectOutput(f.hp.id))
        compare(f.audio.calls, [])
        f.audio.physicalSinks = [Object.assign({}, duplicate, { profileDevice: "" })]
        f.obs.routes = [Object.assign({}, f.hp, { profileDevices: [0] })]
        verify(!f.svc.selectOutput(f.hp.id))
        compare(f.audio.calls, [])
    }
}
