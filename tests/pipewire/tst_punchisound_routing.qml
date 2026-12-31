// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import Punchi.Kde

TestCase {
    name: "PunchiSoundRouting"
    id: testCase
    property bool monitorRoute: false
    property int unexpectedStops: 0
    AudioEqualizerControl {
        id: control
        onStateChanged: {
            if (testCase.monitorRoute && !active)
                ++testCase.unexpectedStops
        }
    }

    function cleanup() {
        monitorRoute = false
        control.setEnabled(false)
    }

    function test_smartFilterReceivesFramesAndPreservesTarget() {
        control.setTargetOutput("test.speakers", "Virtual", 2, "")
        tryCompare(control, "available", true, 3000)
        control.setEnabled(true)
        tryCompare(control, "headroomVerified", true, 3500)
        monitorRoute = true
        // Keep both mode boundaries away from graph startup and teardown.
        wait(500)
        control.setSoundMode("music", 60)
        tryCompare(control, "limiterVerified", true, 3500)
        // Capture a sustained interval before testing reconfiguration.
        wait(2400)
        compare(control.limiterVerified, true)
        compare(control.headroomVerified, false)
        const flatPreamp = control.preampDb
        control.setGains([8, 0, 0, 0, 0, 0], true)
        tryCompare(control, "limiterVerified", false, 500)
        compare(control.activeSoundMode, "music")
        tryCompare(control, "limiterVerified", true, 2000)
        compare(control.gains[0], 8)
        tryVerify(() => control.preampDb < flatPreamp, 1500)
        control.setOutputVolume(1.15)
        tryCompare(control, "limiterVerified", true, 2000)
        compare(control.activeSoundMode, "music")
        control.setSoundMode("off", 60)
        tryCompare(control, "headroomVerified", true, 3500)
        compare(control.limiterVerified, false)
        wait(500)
        compare(unexpectedStops, 0)
    }
}
