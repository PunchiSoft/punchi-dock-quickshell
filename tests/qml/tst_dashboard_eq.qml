// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../config"
import "../../services"
import "../../modules/topbar"
import "../../modules/settings"
import "../../config/PunchiAudioEqualizerPolicy.js" as EqPolicy
import "../../config/PunchiProfileDocument.js" as ProfileDocument

TestCase {
    id: test
    name: "DashboardAudioEqualizer"
    when: windowShown
    visible: true
    width: 600
    height: 400

    Component { id: settingsFixture; PunchiShellSettings {} }
    Component {
        id: editFixture
        PunchiSettingsEditService {
            settings: PunchiShellSettings {}
        }
    }

    Component {
        id: fakeEqProviderFixture
        QtObject {
            property bool available: true
            property bool virtualMachine: false
            property bool externalEqDetected: false
            property string unavailableReason: ""
            property string unsupportedModeLabel: ""
            property bool enabled: false
            property bool active: false
            property bool headroomVerified: true
            property string targetNodeName: ""
            property string targetDescription: ""
            property var gains: [0, 0, 0, 0, 0, 0]
            property real preampDb: 0
            property bool retargetedWhileEnabled: false
            property int setEnabledCalls: 0
            property int setBandCalls: 0
            function setEnabled(v) { enabled = v; active = v && available; setEnabledCalls += 1 }
            function setGains(g, ramp) { gains = g }
            function setBandGain(i, v) { setBandCalls += 1 }
            function setTargetOutput(node, desc, ch, prof) {
                if (enabled && targetNodeName !== node) retargetedWhileEnabled = true
                targetNodeName = node
                targetDescription = desc
            }
        }
    }
    Component {
        id: fakeAudioProviderFixture
        QtObject {
            property bool ready: true
            property string nodeName: "bluez_output.AA_BB.a2dp-sink"
            property string description: "WH-1000XM5 (A2DP)"
            property int channelCount: 2
            property string profileName: "a2dp-sink"
        }
    }
    Component {
        id: serviceFixture
        PunchiAudioEqualizerService {}
    }
    Component {
        id: eqUiFixture
        PunchiTopBarMediaEqualizer {
            width: 480
            reducedMotion: true
        }
    }
    Component {
        id: dashboardCardFixture
        PunchiDashboardSettingsCard {
            settings: PunchiShellSettings {}
        }
    }

    function test_servicePerOutputProfilesAndFallbackGates() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        s.topBarClockMediaEqualizerEnabled = true

        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })

        // Starts OFF/Flat for unseen Bluetooth output.
        compare(svc.eqEnabled, false)
        compare(svc.preset, "flat")

        // Enable Powerful preset on Bluetooth headphones.
        svc.setPreset("powerful")
        svc.setEnabled(true)
        compare(svc.eqEnabled, true)
        compare(svc.preset, "powerful")
        compare(prov.enabled, true)

        // Switching default output to laptop speakers cleanly loads OFF/Flat!
        audio.nodeName = "alsa_output.pci.analog-stereo"
        audio.description = "Built-in Audio"
        verify(!prov.retargetedWhileEnabled)
        compare(svc.eqEnabled, false)
        compare(svc.preset, "flat")
        compare(prov.enabled, false)

        // Switching back to Bluetooth restores Powerful ON automatically!
        audio.nodeName = "bluez_output.AA_BB.a2dp-sink"
        audio.description = "WH-1000XM5 (A2DP)"
        compare(svc.eqEnabled, true)
        compare(svc.preset, "powerful")
        compare(prov.enabled, true)

        // Fallback: if provider becomes unavailable (e.g. HFP/VM/external EQ),
        // provider.setEnabled(false) is enforced while saved profile stays intact!
        prov.available = false
        prov.unavailableReason = "unsupported-mode"
        prov.unsupportedModeLabel = "HFP/HSP"
        compare(prov.enabled, false)
        compare(s.topBarMediaEqProfiles["bluez_output.AA_BB.a2dp-sink"].preset, "powerful")
    }

    function test_fullProfileMapPreservesSavedOutputs() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        for (let i = 0; i < 32; ++i)
            verify(s.setTopBarMediaEqProfile("output." + i, true, "flat", [0,0,0,0,0,0]))
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        verify(!svc.available)
        svc.setEnabled(true)
        verify(!svc.eqEnabled && !prov.enabled)
        compare(Object.keys(s.topBarMediaEqProfiles).length, 32)
        audio.nodeName = "output.0"
        verify(svc.available && prov.enabled)
        svc.setBandGain(2, 4)
        compare(s.topBarMediaEqProfiles["output.0"].gains[2], 4)
    }

    function test_mediaEqUiControlsAndFourColorModes() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        s.topBarClockMediaEqualizerEnabled = true
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })

        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc })
        const powerSw = findChild(ui, "clockMediaEqPowerSwitch")
        const body = findChild(ui, "clockMediaEqBody")
        verify(powerSw !== null && body !== null)

        // Starts compact while OFF; toggling power switch ON shows body directly in 1 click, OFF hides it.
        compare(body.visible, false)
        powerSw.checked = true
        powerSw.toggled()
        compare(svc.eqEnabled, true)
        compare(body.visible, true)

        // All 6 band sliders spread evenly across the card width.
        const s0 = findChild(ui, "clockMediaEqBandSlider-0")
        const s5 = findChild(ui, "clockMediaEqBandSlider-5")
        verify(s0 !== null && s5 !== null)
        wait(20)
        verify(s5.mapToItem(ui, 0, 0).x > ui.width * 0.65)

        // Output volume column (with 150% KDE boost color shift + mute toggle).
        const fakeAudioCtrl = createTemporaryQmlObject(
            'import QtQml; QtObject { property bool ready: true; property int percent: 125; property int maximumPercent: 150; property bool muted: false; property string iconName: "audio-volume-high"; function beginGesture() {} function endGesture() {} function setPercent(v) { percent = Math.max(0, Math.min(maximumPercent, v)); return true } function toggleMute() { muted = !muted; return true } }',
            test)
        ui.audio = fakeAudioCtrl
        const volSection = findChild(ui, "clockMediaEqVolumeSection")
        const volSlider = findChild(ui, "clockMediaEqVolumeSlider")
        const muteBtn = findChild(ui, "clockMediaEqMuteButton")
        verify(volSection !== null && volSlider !== null && muteBtn !== null)
        verify(volSection.visible)
        compare(volSlider.to, 150)
        compare(volSlider.value, 125)
        verify(ui.volumeAccentColor(125, false) !== ui.volumeAccentColor(80, false))
        muteBtn.clicked()
        compare(fakeAudioCtrl.muted, true)

        // Apply Powerful preset.
        svc.setPreset("powerful")
        compare(svc.gains[0], 5.0)
        compare(svc.preampDb, -6.0)
        const preamp = findChild(ui, "clockMediaEqPreampReadout")
        verify(preamp.visible)
        prov.headroomVerified = false
        verify(!preamp.visible)
        prov.headroomVerified = true

        // Verify all 4 color modes evaluate cleanly without error.
        for (const mode of ["gradient", "plasma", "level", "custom"]) {
            s.topBarMediaEqColorMode = mode
            compare(ui.colorMode, mode)
            verify(ui.bandTipColor(5.0, true) !== undefined)
            verify(ui.bandTipColor(-10.0, true) !== undefined)
        }

        // Reset button returns to flat.
        const resetBtn = findChild(ui, "clockMediaEqResetButton")
        verify(resetBtn !== null)
        resetBtn.clicked()
        compare(svc.preset, "flat")
        compare(svc.gains, [0, 0, 0, 0, 0, 0])

        // Toggling power switch OFF disables and collapses cleanly.
        powerSw.checked = false
        powerSw.toggled()
        compare(svc.eqEnabled, false)
        compare(body.visible, false)
    }

    function test_settingsCardOptInColorModesAndVmDisabled() {
        const availableProbe = createTemporaryObject(fakeEqProviderFixture, test)
        const card = createTemporaryObject(dashboardCardFixture, test, {
            equalizerProbe: availableProbe
        })
        const sw = findChild(card, "topBarClockMediaEqualizerEnabled")
        const modeCombo = findChild(card, "topBarMediaEqColorMode")
        verify(sw !== null && modeCombo !== null)

        compare(sw.checked, true)
        compare(sw.enabled, true)

        card.settings.topBarClockMediaEqualizerEnabled = false
        compare(sw.checked, false)
        card.settings.topBarClockMediaEqualizerEnabled = true
        compare(sw.checked, true)
        card.settings.topBarMediaEqColorMode = "custom"
        compare(card.settings.topBarMediaEqCustomColor, "#3daee9")

        // Simulated Virtual Machine probe disables switch while keeping it visible.
        const vmProbe = createTemporaryObject(fakeEqProviderFixture, test, {
            available: false, virtualMachine: true, unavailableReason: "virtual-machine"
        })
        card.equalizerProbe = vmProbe
        const notice = findChild(card, "topBarClockMediaEqualizerNotice")
        verify(notice !== null)
        verify(sw.visible)
        verify(!sw.enabled)
        verify(!sw.checked)
        verify(notice.visible)
        compare(notice.text, "The equalizer is not available in virtual machines.")

        // Simulated unsupported PipeWire setup keeps switch disabled with approved notice.
        const noPwProbe = createTemporaryObject(fakeEqProviderFixture, test, {
            available: false, virtualMachine: false, unavailableReason: "no-pipewire"
        })
        card.equalizerProbe = noPwProbe
        verify(sw.visible)
        verify(!sw.enabled)
        verify(notice.visible)
        compare(notice.text, "Your system's audio setup does not support the equalizer.")
    }

    function test_approvedNoticesAndSingleBandReset() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        s.topBarClockMediaEqualizerEnabled = true
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc })

        const statusLabel = findChild(ui, "clockMediaEqStatusNotice")
        const outputLabel = findChild(ui, "clockMediaEqOutputLabel")
        const preampTip = findChild(ui, "clockMediaEqPreampTooltip")
        verify(statusLabel !== null && outputLabel !== null && preampTip !== null)

        // Approved output scope caption and preamp tooltip.
        compare(outputLabel.text,
            "Applies to WH-1000XM5 (A2DP). Switching the media player does not change the audio output.")
        compare(preampTip.text,
            "Automatically lowers the overall level slightly to prevent distortion when boosting frequencies.")

        // External EQ conflict notice.
        prov.available = false
        prov.externalEqDetected = true
        prov.unavailableReason = "external-eq"
        compare(statusLabel.visible, true)
        compare(statusLabel.text,
            "Another equalizer is already active. Turn it off first to use this one.")

        // Bluetooth call (HFP/HSP) notice.
        prov.externalEqDetected = false
        prov.unavailableReason = "unsupported-mode"
        prov.unsupportedModeLabel = "HFP/HSP"
        compare(statusLabel.text, "Paused during a call.")

        // Non-HFP unsupported mode notice (e.g. Surround 5.1).
        prov.unsupportedModeLabel = "Surround 5.1"
        compare(statusLabel.text,
            "Paused because the current audio mode (Surround 5.1) is not supported.")

        // No compatible output notice.
        prov.unavailableReason = "no-output"
        prov.unsupportedModeLabel = ""
        compare(statusLabel.text,
            "No compatible audio output is available right now.")

        // Restore availability and test single-band gain adjustment + reset.
        prov.available = true
        prov.unavailableReason = ""
        svc.setEnabled(true)
        svc.setPreset("powerful")
        compare(svc.gains[0], 5.0)
        svc.setBandGain(0, 0.0)
        compare(svc.gains[0], 0.0)
        compare(svc.preset, "custom")
    }

    function test_policyBandsPresetsAndPreamp() {
        compare(EqPolicy.bands.length, 6)
        compare(EqPolicy.bands.map(b => b.freq), [60, 170, 400, 1000, 3500, 10000])

        // Flat preset has 0 dB preamp.
        const flat = EqPolicy.presetGains("flat")
        compare(flat, [0, 0, 0, 0, 0, 0])
        compare(EqPolicy.computePreampDb(flat), 0.0)
        fuzzyCompare(EqPolicy.preampLinear(0.0), 1.0, 0.0001)
        compare(EqPolicy.detectPreset(flat), "flat")

        // Powerful (Potente) preset max boost is +5.0 dB -> preamp -6.0 dB (~0.5012 linear).
        const powerful = EqPolicy.presetGains("powerful")
        compare(powerful, [5.0, 3.5, 0.5, 1.5, 3.5, 4.5])
        compare(EqPolicy.computePreampDb(powerful), -6.0)
        fuzzyCompare(EqPolicy.preampLinear(-6.0), 0.5012, 0.001)
        compare(EqPolicy.detectPreset(powerful), "powerful")

        // Cut-only curve needs 0.0 dB preamp.
        compare(EqPolicy.computePreampDb([-6, -3, 0, -2, -4, -1]), 0.0)

        // Gain clamping, 0.5 dB step snapping, and non-finite rejection.
        compare(EqPolicy.clampGain(15.2), 12.0)
        compare(EqPolicy.clampGain(-18.0), -12.0)
        compare(EqPolicy.clampGain(2.3), 2.5)
        compare(EqPolicy.clampGain(NaN), 0.0)
        compare(EqPolicy.clampGain(Infinity), 0.0)

        // Custom preset detection.
        compare(EqPolicy.detectPreset([1.0, 0.0, 0.0, 0.0, 0.0, 0.0]), "custom")

        // Color modes and hex validation.
        for (const m of ["plasma", "gradient", "level", "custom"]) {
            verify(EqPolicy.validColorMode(m))
            compare(EqPolicy.normalizeColorMode(m), m)
        }
        verify(!EqPolicy.validColorMode("rainbow"))
        compare(EqPolicy.normalizeColorMode("rainbow"), "gradient")
        verify(EqPolicy.validHexColor("#3daee9"))
        verify(EqPolicy.validHexColor("#FF00AA"))
        verify(!EqPolicy.validHexColor("red"))
        verify(!EqPolicy.validHexColor("#12345"))
    }

    function test_persistencePerOutputProfilesAndRoundTrip() {
        const s = createTemporaryObject(settingsFixture, test)
        compare(s.topBarClockMediaEqualizerEnabled, true)
        compare(s.topBarMediaEqColorMode, "gradient")
        compare(s.topBarMediaEqCustomColor, "#3daee9")
        compare(Object.keys(s.topBarMediaEqProfiles).length, 0)

        // Save distinct profiles for two devices.
        verify(s.setTopBarMediaEqProfile("bluez_output.AA_BB.a2dp-sink", true, "powerful", EqPolicy.presetGains("powerful")))
        verify(s.setTopBarMediaEqProfile("alsa_output.pci-0000.analog-stereo", false, "flat", EqPolicy.flatGains()))
        compare(s.topBarMediaEqProfiles["bluez_output.AA_BB.a2dp-sink"].enabled, true)
        compare(s.topBarMediaEqProfiles["bluez_output.AA_BB.a2dp-sink"].preset, "powerful")
        compare(s.topBarMediaEqProfiles["alsa_output.pci-0000.analog-stereo"].enabled, false)

        // Reject unsafe keys.
        verify(!s.setTopBarMediaEqProfile("__proto__", true, "flat", EqPolicy.flatGains()))
        verify(!s.setTopBarMediaEqProfile("", true, "flat", EqPolicy.flatGains()))

        // ProfileDocument round-trip.
        s.topBarClockMediaEqualizerEnabled = false
        s.topBarMediaEqColorMode = "custom"
        s.topBarMediaEqCustomColor = "#ff5500"
        const parsed = ProfileDocument.parse(ProfileDocument.serialize(s.snapshot()))
        verify(parsed.ok)
        compare(parsed.profile.topBarClockMediaEqualizerEnabled, false)
        compare(parsed.profile.topBarMediaEqColorMode, "custom")
        compare(parsed.profile.topBarMediaEqCustomColor, "#ff5500")
        compare(parsed.profile.topBarMediaEqProfiles["bluez_output.AA_BB.a2dp-sink"].preset, "powerful")

        // Reject invalid fields in ProfileDocument.
        const badColor = JSON.parse(JSON.stringify(s.snapshot()))
        badColor.topBarMediaEqCustomColor = "not-a-color"
        compare(ProfileDocument.validate(badColor), "invalid-field")

        const badMode = JSON.parse(JSON.stringify(s.snapshot()))
        badMode.topBarMediaEqColorMode = "neon"
        compare(ProfileDocument.validate(badMode), "invalid-field")

        // Older profile restores clean defaults.
        const legacy = createTemporaryObject(settingsFixture, test)
        legacy.topBarClockMediaEqualizerEnabled = false
        verify(legacy.restore({ version: 24 }))
        compare(legacy.topBarClockMediaEqualizerEnabled, true)
        compare(legacy.topBarMediaEqColorMode, "gradient")
        compare(Object.keys(legacy.topBarMediaEqProfiles).length, 0)

        // Draft edit service Apply / Cancel / Reset.
        const editor = createTemporaryObject(editFixture, test)
        editor.begin()
        editor.draft.topBarClockMediaEqualizerEnabled = false
        editor.draft.topBarMediaEqColorMode = "level"
        verify(editor.dirty)
        editor.cancel()
        compare(editor.settings.topBarClockMediaEqualizerEnabled, true)
        compare(editor.settings.topBarMediaEqColorMode, "gradient")

        editor.begin()
        editor.draft.topBarClockMediaEqualizerEnabled = false
        editor.draft.topBarMediaEqColorMode = "level"
        editor.apply()
        compare(editor.settings.topBarClockMediaEqualizerEnabled, false)
        compare(editor.settings.topBarMediaEqColorMode, "level")

        editor.settings.reset()
        compare(editor.settings.topBarClockMediaEqualizerEnabled, true)
        compare(editor.settings.topBarMediaEqColorMode, "gradient")
    }
}
