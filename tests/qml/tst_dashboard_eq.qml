// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import QtQuick.Controls as Controls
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
            property bool soundModeAvailable: true
            property bool limiterVerified: false
            property string soundMode: "off"
            property int intensity: 50
            property string activeSoundMode: "off"
            property string targetNodeName: ""
            property string targetDescription: ""
            property var gains: [0, 0, 0, 0, 0, 0]
            property real reductionDb: 0
            property real preampDb: 0
            property bool retargetedWhileEnabled: false
            property int setEnabledCalls: 0
            property int setBandCalls: 0
            function setEnabled(v) { enabled = v; active = v && available; if (!active) { limiterVerified = false; activeSoundMode = "off" } setEnabledCalls += 1 }
            function setGains(g, ramp) { gains = g }
            function setBandGain(i, v) { setBandCalls += 1 }
            function setSoundMode(m, i) {
                soundMode = m
                intensity = i
                activeSoundMode = (enabled && available && m !== "off") ? m : "off"
                limiterVerified = (enabled && available && m !== "off")
            }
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
            property string portName: "headset-output"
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
    Component {
        id: noticesCardFixture
        PunchiDockNoticesSettings {
            settings: PunchiShellSettings {}
        }
    }
    Component {
        id: warningServiceFixture
        PunchiAudioWarningService {}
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

    Component {
        id: balloonFixture
        PunchiTopBarClockBalloon {
            width: 700
            height: implicitHeight
            reducedMotion: true
            mediaLayout: "sideArtwork"
        }
    }

    function test_equalizerSwitchKeepsDashboardFrame() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.topBarClockMediaEqualizerEnabled = true
        const service = createTemporaryObject(serviceFixture, test, {
            provider: createTemporaryObject(fakeEqProviderFixture, test),
            audioProvider: createTemporaryObject(fakeAudioProviderFixture, test),
            settings: settings
        })
        const balloon = createTemporaryObject(balloonFixture, test, { equalizer: service })
        verify(waitForRendering(balloon))
        const frame = balloon.height
        balloon.currentTab = 2
        const scroll = findChild(balloon, "clockMediaScroll")
        verify(waitForRendering(scroll))
        const bypassHeight = scroll.contentHeight
        const tracks = findChild(balloon, "clockMediaEqTracks")
        const position = tracks.mapToItem(balloon, 0, 0)
        verify(tracks.visible && tracks.height > 0)
        service.setEnabled(true)
        verify(waitForRendering(scroll))
        compare(scroll.contentHeight, bypassHeight)
        compare(tracks.mapToItem(balloon, 0, 0), position)
        const lastCard = findChild(balloon, "clockMediaEqualizerSection")
        tryVerify(() => scroll.contentHeight >= scroll.height - 1
            && Math.abs(lastCard.mapToItem(scroll, 0, lastCard.height).y - scroll.contentHeight) <= 1)
        const band = findChild(balloon, "clockMediaEqBandSlider-0")
        const intensity = findChild(balloon, "clockMediaEqIntensitySlider")
        tryVerify(() => band.height > 0 && band.height === intensity.height)
        compare(balloon.height, frame)
        compare(scroll.interactive, scroll.contentHeight > scroll.height + 1)
        service.setEnabled(false)
        verify(waitForRendering(scroll))
        compare(scroll.contentHeight, bypassHeight)
        compare(tracks.mapToItem(balloon, 0, 0), position)
        compare(balloon.height, frame)
    }

    function test_reorganizedMediaAndEqualizerControls() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.topBarClockMediaEqualizerEnabled = true
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        const service = createTemporaryObject(serviceFixture, test, {
            provider: createTemporaryObject(fakeEqProviderFixture, test),
            audioProvider: audio,
            settings: settings
        })
        const balloon = createTemporaryObject(balloonFixture, test, {
            equalizer: service,
            audio: { ready: true, percent: 80, maximumPercent: 100, muted: false }
        })
        balloon.currentTab = 2
        service.setEnabled(true)
        const scroll = findChild(balloon, "clockMediaScroll")
        verify(waitForRendering(scroll))
        const eq = findChild(balloon, "clockMediaEqualizerSection")
        const brand = findChild(eq, "clockMediaEqBrandLabel")
        const power = findChild(eq, "clockMediaEqPowerSwitch")
        const pill = findChild(eq, "clockMediaEqHeaderStatusPill")
        const effectLabel = findChild(eq, "clockMediaEqEffectLabel")
        const volumeLabel = findChild(eq, "clockMediaEqVolumeLabel")
        verify(brand && power && pill && effectLabel && volumeLabel)
        verify(power.mapToItem(eq, 0, 0).x >= brand.mapToItem(eq, brand.width, 0).x)
        verify(pill.visible && pill.mapToItem(eq, 0, 0).x >= power.mapToItem(eq, power.width, 0).x)
        verify(Math.abs(power.mapToItem(eq, 0, power.height / 2).y
            - brand.mapToItem(eq, 0, brand.height / 2).y) <= 2)
        verify(effectLabel.visible && effectLabel.text.length > 0)
        verify(volumeLabel.visible && volumeLabel.text.length > 0)
    }

    Component {
        id: outputFixture
        QtObject {
            property string activeId: "headphones"
            property string activeFriendlyName: "Headphones"
            property string activeTransportLabel: "Bluetooth"
            property var activeOutput: ({ id: activeId, friendlyName: activeFriendlyName,
                available: true, sinkName: "bluez_output.AA_BB.a2dp-sink" })
            property var outputs: [activeOutput, { id: "screen", friendlyName: "Monitor", available: true }]
            property bool requestPending: false
            signal outputSwitchConfirmed(string id, string sink)
        }
    }

    function test_outputSelectorSharesEqualizerSpace() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.topBarClockMediaEqualizerEnabled = true
        const service = createTemporaryObject(serviceFixture, test, {
            provider: createTemporaryObject(fakeEqProviderFixture, test),
            audioProvider: createTemporaryObject(fakeAudioProviderFixture, test),
            settings: settings
        })
        const balloon = createTemporaryObject(balloonFixture, test, {
            equalizer: service, audioOutputs: createTemporaryObject(outputFixture, test)
        })
        balloon.currentTab = 2
        const scroll = findChild(balloon, "clockMediaScroll")
        const eq = findChild(balloon, "clockMediaEqualizerSection")
        verify(waitForRendering(scroll))
        verify(findChild(balloon, "clockMediaOutputToggle").enabled)
        service.setEnabled(true)
        verify(waitForRendering(scroll))
        const frame = balloon.height
        const toggle = findChild(balloon, "clockMediaOutputToggle")
        const outputIcon = findChild(eq, "clockMediaOutputIcon")
        verify(outputIcon.visible && outputIcon.width > 0)
        const shield = findChild(eq, "clockMediaEqHeaderStatusPill")
        verify(shield.visible)
        const playingPosition = toggle.mapToItem(eq, 0, 0)
        const playingWidth = toggle.width
        const iconPosition = outputIcon.mapToItem(eq, 0, 0)
        for (const playing of [false, true]) {
            service.provider.active = playing
            verify(waitForRendering(scroll))
            compare(shield.visible, playing)
            compare(toggle.mapToItem(eq, 0, 0), playingPosition)
            compare(toggle.width, playingWidth)
            compare(outputIcon.mapToItem(eq, 0, 0), iconPosition)
        }
        const top = toggle.mapToItem(scroll, 0, 0).y
        const brand = findChild(eq, "clockMediaEqBrandLabel")
        const power = findChild(eq, "clockMediaEqPowerSwitch")
        const body = findChild(eq, "clockMediaEqBody")
        const soundModeIcon = findChild(eq, "clockMediaEqSoundModeIcon")
        const soundModeCombo = findChild(eq, "clockMediaEqSoundModeCombo")
        verify(top > 0 && toggle.width > 0 && soundModeIcon && soundModeCombo)
        verify(toggle.mapToItem(eq, 0, 0).x >= brand.mapToItem(eq, brand.width, 0).x)
        verify(power.mapToItem(eq, power.width, 0).x <= toggle.mapToItem(eq, 0, 0).x)
        verify(toggle.mapToItem(eq, toggle.width, 0).x <= eq.width)
        verify(Math.abs(toggle.mapToItem(eq, 0, toggle.height / 2).y
            - brand.mapToItem(eq, 0, brand.height / 2).y) <= 2)
        // Right-hand labels and combos share identical vertical columns across both rows.
        verify(Math.abs(outputIcon.mapToItem(eq, 0, 0).x
            - soundModeIcon.mapToItem(eq, 0, 0).x) <= 1)
        verify(Math.abs(toggle.mapToItem(eq, 0, 0).x
            - soundModeCombo.mapToItem(eq, 0, 0).x) <= 1)
        verify(Math.abs(toggle.width - soundModeCombo.width) <= 1)
        verify(!findChild(balloon, "clockMediaEqOutputLabel").visible)
        mouseClick(toggle)
        tryCompare(toggle.popup, "opened", true)
        verify(body.visible)
        verify(toggle.popup.width >= toggle.width)
        const popupLeft = toggle.mapToItem(balloon, toggle.popup.x, 0).x
        verify(popupLeft >= -1 && popupLeft + toggle.popup.width <= balloon.Window.width + 1)
        const picker = toggle.popup.contentItem.item
        verify(waitForRendering(picker))
        compare(toggle.mapToItem(scroll, 0, 0).y, top)
        verify(picker.mapToItem(scroll, 0, picker.height).y <= scroll.height + 1)
        compare(balloon.height, frame)
        const list = findChild(picker, "audioOutputList")
        const devices = balloon.audioOutputs.outputs.slice()
        for (let i = 0; i < 12; ++i)
            devices.push({ id: "usb" + i, friendlyName: "USB " + i, available: true })
        balloon.audioOutputs.outputs = devices
        tryCompare(list, "count", devices.length)
        tryCompare(list, "height", 3 * list.rowHeight + 2 * list.spacing)
        verify(list.contentHeight > list.height)
        list.positionViewAtEnd()
        tryVerify(() => list.itemAtIndex(devices.length - 1) !== null)
        compare(balloon.height, frame)
        picker.outputSelected("headphones")
        tryCompare(toggle.popup, "visible", false)
        verify(body.visible)
        mouseClick(toggle)
        balloon.currentTab = 0
        balloon.currentTab = 2
        tryCompare(toggle.popup, "visible", false)
        verify(body.visible)
        balloon.width = 580
        verify(waitForRendering(scroll))
        const midToggle = findChild(balloon, "clockMediaOutputToggle")
        verify(midToggle.visible && midToggle.width > 0)
        verify(midToggle.mapToItem(eq, midToggle.width, 0).x <= eq.width + 1)
        verify(midToggle.mapToItem(eq, 0, 0).y >= brand.mapToItem(eq, 0, brand.height).y)
        balloon.width = 350
        verify(waitForRendering(scroll))
        const narrow = findChild(balloon, "clockMediaOutputToggle")
        verify(narrow.visible && narrow.width > 0)
        verify(narrow.mapToItem(eq, 0, 0).y >= brand.mapToItem(eq, 0, brand.height).y)
        balloon.width = 700
        verify(waitForRendering(scroll))
        service.provider.available = false
        service.provider.unavailableReason = "unsupported-mode"
        service.provider.unsupportedModeLabel = "HFP/HSP"
        verify(waitForRendering(scroll))
        const pausedNotice = findChild(eq, "clockMediaEqStatusNotice")
        verify(pausedNotice && pausedNotice.visible)
        verify(!findChild(eq, "clockMediaEqPresetCombo").visible)
        verify(!findChild(eq, "clockMediaEqSoundModeCombo").visible)
        service.provider.available = true
        service.provider.unavailableReason = ""
        service.provider.unsupportedModeLabel = ""
        balloon.showOutputSelector = false
        tryVerify(() => findChild(balloon, "clockMediaEqOutputLabel").visible)
    }

    function test_outputSelectorStandaloneWhenEqualizerHidden() {
        const settings = createTemporaryObject(settingsFixture, test)
        settings.topBarClockMediaEqualizerEnabled = false
        const service = createTemporaryObject(serviceFixture, test, {
            provider: createTemporaryObject(fakeEqProviderFixture, test),
            audioProvider: createTemporaryObject(fakeAudioProviderFixture, test),
            settings: settings
        })
        const balloon = createTemporaryObject(balloonFixture, test, {
            equalizer: service, audioOutputs: createTemporaryObject(outputFixture, test)
        })
        balloon.currentTab = 2
        const scroll = findChild(balloon, "clockMediaScroll")
        verify(waitForRendering(scroll))
        const eqLoader = findChild(balloon, "clockMediaEqualizerLoader")
        const standalone = findChild(balloon, "clockMediaOutputSection")
        verify(eqLoader && !eqLoader.active)
        verify(standalone && standalone.visible)
        const toggle = findChild(standalone, "clockMediaOutputToggle")
        verify(toggle && toggle.visible && toggle.enabled)
        mouseClick(toggle)
        tryCompare(toggle.popup, "opened", true)
        const picker = toggle.popup.contentItem.item
        verify(waitForRendering(picker))
        const list = findChild(picker, "audioOutputList")
        compare(list.count, 2)
        keyClick(Qt.Key_Escape)
        tryCompare(toggle.popup, "visible", false)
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

        // The saved profile remains readable before the first activation.
        compare(body.visible, true)
        verify(!findChild(ui, "clockMediaEqBandSlider-0").enabled)
        verify(!findChild(ui, "clockMediaEqPresetCombo").enabled)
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

        // Page scrolling must not change a band until it has explicit focus.
        verify(!s0.activeFocus)
        mouseWheel(s0, 10, 20, 0, 120)
        compare(svc.gains[0], 0)
        s0.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Up)
        compare(svc.gains[0], 0.5)
        mouseWheel(s0, 10, 20, 0, 120)
        compare(svc.gains[0], 1)
        mouseClick(s0, 10, 20, Qt.MiddleButton)
        compare(svc.gains[0], 0)

        svc.setBandGain(0, 3)
        const taps = touchEvent(s0)
        taps.press(0, s0, 10, 20).commit()
        taps.release(0, s0, 10, 20).commit()
        taps.press(0, s0, 10, 20).commit()
        taps.release(0, s0, 10, 20).commit()
        tryVerify(() => svc.gains[0] === 0)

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

        // Bypass locks only the EQ and keeps the output controls usable.
        svc.setPreset("powerful")
        powerSw.checked = false
        powerSw.toggled()
        compare(svc.eqEnabled, false)
        verify(body.visible && s0.visible && !s0.enabled && !s5.enabled)
        verify(!resetBtn.enabled && !findChild(ui, "clockMediaEqModeSwitch").enabled)
        verify(!findChild(ui, "clockMediaEqCurveCanvas").activeSnapshot)
        verify(!preamp.visible && !prov.enabled)
        verify(volSlider.enabled && muteBtn.enabled)
        mouseClick(s0, 10, 20)
        mouseClick(s0, 10, 20, Qt.MiddleButton)
        mouseWheel(s0, 10, 20, 0, 120)
        compare(s0.value, 5)
        compare(svc.preset, "powerful")
        verify(!svc.eqEnabled && !prov.enabled)
        mouseClick(muteBtn)
        verify(!fakeAudioCtrl.muted)
        mouseClick(powerSw)
        verify(svc.eqEnabled && prov.enabled && s0.enabled)
        compare(svc.gains[0], 5)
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

        // With processing off only identify the output.
        compare(outputLabel.text, "WH-1000XM5 (A2DP)")
        svc.setEnabled(true)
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

    function test_modeSwitchRemembersLastEffectWithoutTouchingEq() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        svc.setEnabled(true)
        svc.setPreset("jazz")
        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc, width: 680 })
        const toggle = findChild(ui, "clockMediaEqModeSwitch")
        const modes = findChild(ui, "clockMediaEqSoundModeCombo")
        const reset = findChild(ui, "clockMediaEqResetButton")
        verify(reset.icon.name.length > 0 && reset.Accessible.name.length > 0)
        verify(toggle.Accessible.name.length > 0)
        compare(toggle.checked, false)
        compare(modes.enabled, false)
        compare(modes.displayText, "Off")
        compare(modes.count, 6)
        toggle.forceActiveFocus()
        keyClick(Qt.Key_Space)
        compare(svc.soundMode, "auto")
        compare(modes.enabled, true)
        modes.activated(ui.soundModeIndex("cinema"))
        svc.setIntensity(65)
        keyClick(Qt.Key_Space)
        compare(svc.soundMode, "off")
        compare(svc.eqEnabled, true)
        compare(svc.gains, EqPolicy.presetGains("jazz"))
        compare(s.topBarMediaEqProfiles[svc.targetNodeName].lastSoundMode, "cinema")
        svc.setPreset("pop")
        svc.loadProfileForTarget(false)
        keyClick(Qt.Key_Space)
        compare(svc.soundMode, "cinema")
        compare(modes.displayText, "Cinema")
        compare(svc.intensity, 65)
        compare(svc.preset, "pop")
        compare(prov.soundMode, "cinema")
    }

    function test_presetDropdownScrollsAndKeepsBandsVisible() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        svc.setEnabled(true)
        svc.setPreset("lessTreble")
        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc })
        const combo = findChild(ui, "clockMediaEqPresetCombo")
        const bands = findChild(ui, "clockMediaEqBandsRow")
        const intensity = findChild(ui, "clockMediaEqIntensitySlider")
        waitForRendering(ui)
        const before = intensity.mapToItem(ui, 0, 0)
        const panelHeight = ui.implicitHeight
        combo.forceActiveFocus()
        keyClick(Qt.Key_Space)
        tryCompare(combo.popup, "opened", true)
        const list = combo.list
        verify(list instanceof ListView)
        compare(combo.popup.height, combo.visibleRows * combo.rowHeight + combo.popupVerticalPadding)
        verify(combo.visibleRows >= 4 && combo.visibleRows <= 5)
        compare(list.height, combo.visibleRows * combo.rowHeight)
        verify(list.contentHeight > list.height)
        verify(list.interactive)
        if (combo.scroller) {
            const bar = combo.scroller.Controls.ScrollBar.vertical
            tryVerify(() => bar.visible && bar.size < 1 && bar.height > 0)
        }
        compare(bands.visible, true)
        compare(ui.implicitHeight, panelHeight)
        compare(intensity.mapToItem(ui, 0, 0), before)
        compare(combo.popup.parent, combo)
        compare(combo.popup.width, combo.width)
        verify(combo.popup.height <= ui.Window.height)
        verify(list.clip)
        tryVerify(() => list.contentY > 0)
        const y = list.contentY
        mouseWheel(list, 30, 20, 0, 120)
        tryVerify(() => list.contentY < y)
        keyClick(Qt.Key_Escape)
        tryCompare(combo.popup, "visible", false)
        compare(svc.preset, "lessTreble")
        compare(bands.visible, true)
        keyClick(Qt.Key_Space)
        tryCompare(combo.popup, "opened", true)
        keyClick(Qt.Key_Home)
        keyClick(Qt.Key_Return)
        tryCompare(combo.popup, "visible", false)
        compare(svc.preset, "flat")

        // Reach the final named preset with a pointer at desktop width.
        ui.width = 580
        waitForRendering(ui)
        mouseClick(combo)
        tryCompare(combo.popup, "opened", true)
        for (let i = 0; i < combo.visibleRows; ++i) {
            mouseMove(list, 20, Math.floor((i + 0.5) * combo.rowHeight))
            const item = list.itemAtIndex(i)
            verify(item && item.visible && item.opacity > 0)
            compare(item.text, combo.textAt(i))
            compare(combo.popup.visible, true)
        }
        list.positionViewAtEnd()
        const lastNamed = ui.presetIndex("lessTreble")
        tryVerify(() => list.itemAtIndex(lastNamed) !== null)
        mouseClick(list.itemAtIndex(lastNamed))
        tryCompare(combo.popup, "visible", false)
        compare(svc.preset, "lessTreble")
        compare(bands.visible, true)
    }

    function test_extendedPresetsStayIndependentOfSoundMode() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        svc.setEnabled(true)
        svc.setSoundMode("music")
        svc.setIntensity(70)
        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc })
        const combo = findChild(ui, "clockMediaEqPresetCombo")
        compare(combo.count, 15)
        for (const id of ["pop", "electronic", "hiphop", "jazz", "classical",
                          "acoustic", "lessBass", "lessTreble"]) {
            verify(EqPolicy.validPreset(id))
            combo.activated(ui.presetIndex(id))
            compare(svc.preset, id)
            compare(EqPolicy.detectPreset(svc.gains), id)
            compare(svc.soundMode, "music")
            compare(svc.intensity, 70)
            compare(s.topBarMediaEqProfiles[svc.targetNodeName].preset, id)
            if (id.startsWith("less"))
                compare(svc.preampDb, 0)
        }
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

    function test_punchiSoundIndependenceLegacyPortChangeAndUiShield() {
        const s = createTemporaryObject(settingsFixture, test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audio = createTemporaryObject(fakeAudioProviderFixture, test)
        s.topBarClockMediaEqualizerEnabled = true

        // V1: Legacy entry without soundMode/intensity loads cleanly with off + 50.
        s.topBarMediaEqProfiles = {
            "bluez_output.AA_BB.a2dp-sink": {
                enabled: true,
                preset: "powerful",
                gains: EqPolicy.presetGains("powerful")
            }
        }
        const svc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audio, settings: s
        })
        compare(svc.eqEnabled, true)
        compare(svc.preset, "powerful")
        compare(svc.soundMode, "off")
        compare(svc.intensity, 50)
        compare(svc.limiterVerified, false)

        // V2: Selecting Music + 60% leaves EQ gains/preset untouched; resetFlat() leaves Music + 60% untouched.
        svc.setSoundMode("music")
        svc.setIntensity(60)
        compare(svc.preset, "powerful")
        compare(svc.gains, EqPolicy.presetGains("powerful"))
        compare(svc.soundMode, "music")
        compare(svc.intensity, 60)
        compare(svc.limiterVerified, true)

        svc.resetFlat()
        compare(svc.preset, "flat")
        compare(svc.gains, [0, 0, 0, 0, 0, 0])
        compare(svc.soundMode, "music")
        compare(svc.intensity, 60)

        // Switching to Off retains saved intensity (60) and hides verified limiter shield.
        const ui = createTemporaryObject(eqUiFixture, test, { equalizer: svc })
        const brandLabel = findChild(ui, "clockMediaEqBrandLabel")
        const shield = findChild(ui, "clockMediaEqLimiterShield")
        const headerPill = findChild(ui, "clockMediaEqHeaderStatusPill")
        const intSlider = findChild(ui, "clockMediaEqIntensitySlider")
        const intValue = findChild(ui, "clockMediaEqIntensityValue")
        verify(brandLabel !== null && shield !== null && headerPill !== null
            && intSlider !== null && intValue !== null)
        compare(brandLabel.text, "PunchiSound")
        compare(headerPill.visible, true)
        compare(shield.visible, true)
        prov.headroomVerified = false
        const reduction = findChild(ui, "clockMediaEqReduction")
        compare(reduction.text, "Smart anti-clipping")
        const tip = findChild(ui, "clockMediaEqLimiterTooltip")
        compare(tip.targetItem, shield)
        compare(tip.text, "Automatically adjusts audio levels to reduce distortion while preserving clarity.")
        compare(reduction.Accessible.description, tip.text)
        const originalWidth = reduction.width
        prov.reductionDb = 3.5
        compare(svc.reductionDb, 3.5)
        verify(reduction.text.startsWith("Anti-clipping · −"))
        verify(reduction.text.includes("3.5") || reduction.text.includes("3,5"))
        compare(reduction.width, originalWidth)
        prov.preampDb = -17.5
        const preamp = findChild(ui, "clockMediaEqPreampReadout")
        compare(preamp.visible, true)
        compare(svc.preampDb, -17.5)
        verify(preamp.text.includes("17.5") || preamp.text.includes("17,5"))
        prov.limiterVerified = false
        compare(shield.visible, true) // Same live mode while a revision is pending.
        prov.activeSoundMode = "off"
        compare(svc.reductionDb, 0)
        compare(shield.visible, false)
        compare(preamp.visible, false)
        compare(headerPill.visible, false)
        prov.activeSoundMode = "music"
        prov.limiterVerified = true
        compare(intSlider.enabled, true)
        compare(intValue.text, "60%")

        svc.setSoundMode("off")
        compare(svc.intensity, 60)
        compare(shield.visible, false)
        compare(intSlider.enabled, false)
        compare(intValue.text, "\u2014")

        // Returning to Music restores remembered 60%.
        svc.setSoundMode("music")
        compare(svc.intensity, 60)
        compare(intValue.text, "60%")

        // V3: Same-node port change (speakers -> wired jack) resets soundMode to off safely.
        audio.portName = "analog-output-headphones"
        compare(svc.soundMode, "off")
        audio.profileName = "analog-stereo-output"
        compare(svc.soundMode, "off")
        compare(svc.limiterVerified, false)
    }

    function test_audioNoticePrivacy() {
        const s = createTemporaryObject(settingsFixture, test)
        const svc = createTemporaryObject(warningServiceFixture, test, { settings: s, screenLocked: true })
        svc.onExplicitSoundModeActivated("music")
        compare(svc.warningVisible, false)
        compare(s.audioPrecautionsShown, false)
        svc.screenLocked = false
        svc.onExplicitSoundModeActivated("music")
        compare(svc.warningVisible, true)
        svc.screenLocked = true
        compare(svc.warningVisible, false)
    }

    function test_warningTracksChangesWithoutRestartAndSurvivesReload() {
        const s = createTemporaryObject(settingsFixture, test)
        const audio = createTemporaryQmlObject(
            'import QtQml; QtObject { property bool ready: true; property int percent: 99; property bool muted: false; property string nodeId: "one" }', test)
        const svc = createTemporaryObject(warningServiceFixture, test, { audio: audio, settings: s })
        audio.percent = 101
        audio.percent = 135
        compare(svc.warningRevision, 1)
        compare(svc.warningPercent, 135)
        audio.percent = 100
        compare(svc.warningVisible, false)
        audio.percent = 105
        compare(svc.warningVisible, true)
        audio.nodeId = "two"
        compare(svc.warningVisible, false)
        audio.percent = 120
        compare(svc.warningRevision, 2)
        audio.percent = 100
        audio.percent = 110
        audio.muted = true
        compare(svc.warningVisible, false)
        svc.onExplicitSoundModeActivated("music")
        compare(svc.warningKind, "sound-mode")
        const restored = createTemporaryObject(settingsFixture, test)
        verify(restored.restore(s.snapshot()))
        const next = createTemporaryObject(warningServiceFixture, test, { settings: restored })
        next.onExplicitSoundModeActivated("night")
        compare(next.warningVisible, false)
    }

    function test_audioWarningsVolumeThresholdsPersistenceAndAdvancedDisclosure() {
        const s = createTemporaryObject(settingsFixture, test)
        compare(s.audioWarningsEnabled, true)

        // Legacy profile without audioWarningsEnabled restores true.
        s.audioWarningsEnabled = false
        verify(s.restore({ version: 24 }))
        compare(s.audioWarningsEnabled, true)

        // ProfileDocument round-trip.
        s.audioWarningsEnabled = false
        const parsed = ProfileDocument.parse(ProfileDocument.serialize(s.snapshot()))
        verify(parsed.ok)
        compare(parsed.profile.audioWarningsEnabled, false)
        s.audioWarningsEnabled = true

        // General -> Notices and warnings card switch toggles draft cleanly.
        const noticesCard = createTemporaryObject(noticesCardFixture, test)
        const warnSw = findChild(noticesCard, "generalAudioWarningsEnabled")
        verify(warnSw !== null)
        compare(warnSw.checked, true)
        warnSw.checked = false
        warnSw.toggled()
        compare(noticesCard.settings.audioWarningsEnabled, false)

        // Volume > 100% hysteresis: 99% -> 100% -> 101% -> 115% -> 150% -> 100% -> 115%.
        const fakeAudio = createTemporaryQmlObject(
            'import QtQml; QtObject { property bool ready: true; property int percent: 80; property bool muted: false; property string nodeId: "sink-1" }',
            test)
        const prov = createTemporaryObject(fakeEqProviderFixture, test)
        const audioProv = createTemporaryObject(fakeAudioProviderFixture, test)
        const eqSvc = createTemporaryObject(serviceFixture, test, {
            provider: prov, audioProvider: audioProv, settings: s
        })
        const warnSvc = createTemporaryObject(warningServiceFixture, test, {
            audio: fakeAudio, equalizer: eqSvc, settings: s
        })

        // 99% and 100% must NOT trigger.
        fakeAudio.percent = 99
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 0)
        fakeAudio.percent = 100
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 0)

        // Crossing to 101% triggers once.
        fakeAudio.percent = 101
        compare(warnSvc.warningVisible, true)
        compare(warnSvc.warningKind, "volume-boost")
        compare(warnSvc.warningPercent, 101)
        compare(warnSvc.warningRevision, 1)

        // Continuing to 115% and 150% does NOT repeat while staying > 100%.
        warnSvc.dismiss()
        fakeAudio.percent = 115
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 1)
        fakeAudio.percent = 150
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 1)

        // Returning to 100% re-arms; raising again to 115% fires cleanly.
        fakeAudio.percent = 100
        fakeAudio.percent = 115
        compare(warnSvc.warningVisible, true)
        compare(warnSvc.warningPercent, 115)
        compare(warnSvc.warningRevision, 2)

        // Muted above 100% does not fire; unmuting while > 100% fires once.
        warnSvc.dismiss()
        fakeAudio.percent = 80
        fakeAudio.muted = true
        fakeAudio.percent = 120
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 2)

        // Unmuting while still at 120% fires once; switching output resets cleanly; Intensity 100% never triggers volume-boost.
        fakeAudio.muted = false
        compare(warnSvc.warningVisible, true)
        compare(warnSvc.warningPercent, 120)
        compare(warnSvc.warningRevision, 3)
        warnSvc.dismiss()
        fakeAudio.nodeId = "sink-2"
        fakeAudio.percent = 80
        eqSvc.setEnabled(true)
        eqSvc.setIntensity(100)
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 3)

        // First explicit non-Off PunchiSound mode triggers listening precautions once.
        eqSvc.setSoundMode("music")
        compare(warnSvc.warningVisible, true)
        compare(warnSvc.warningKind, "sound-mode")
        compare(warnSvc.warningRevision, 4)
        warnSvc.dismiss()
        eqSvc.setSoundMode("cinema")
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 4)

        // Disabling audioWarningsEnabled suppresses popups while visual indicators stay active.
        s.audioWarningsEnabled = false
        fakeAudio.percent = 100
        fakeAudio.percent = 130
        compare(warnSvc.warningVisible, false)
        compare(warnSvc.warningRevision, 4)

        // Settings -> Advanced audio disclosure toggles cleanly.
        const card = createTemporaryObject(dashboardCardFixture, test)
        const advToggle = findChild(card, "dashboardAdvancedAudioToggle")
        const advBody = findChild(card, "dashboardAdvancedAudioBody")
        verify(advToggle !== null && advBody !== null)
        compare(advBody.visible, false)
        advToggle.clicked()
        compare(advBody.visible, true)
    }
}
