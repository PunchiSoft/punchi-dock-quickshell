// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import QtTest
import "../../services"

TestCase {
    id: test
    name: "AirplaneMode"

    Component {
        id: fixture
        QtObject {
            id: radios
            readonly property QtObject network: QtObject {
                property bool available: true
                property bool hardwareEnabled: true
                property bool enabled: false
                property bool wwanHardwareEnabled: true
                property bool wwanEnabled: true
                property bool rejectWwan: false
                property bool deferWwan: false
                function setEnabled(value: bool): bool { enabled = value; return true }
                function setWwanEnabled(value: bool): bool {
                    if (rejectWwan) return false
                    if (!deferWwan) wwanEnabled = value
                    return true
                }
            }
            readonly property QtObject bluetooth: QtObject {
                property bool available: true
                property bool powered: true
                property bool blocked: false
                property bool reject: false
                function setPowered(value: bool): bool {
                    if (reject) return false
                    powered = value
                    return true
                }
            }
            readonly property PunchiAirplaneModeService service: PunchiAirplaneModeService {
                network: radios.network
                bluetooth: radios.bluetooth
            }
        }
    }

    function test_restoreSurvivesProviderReplacement(): void {
        const radios = createTemporaryObject(fixture, test)
        verify(radios.service.toggle())
        verify(radios.service.active)
        const reloaded = createTemporaryObject(fixture, test)
        reloaded.bluetooth.powered = false
        reloaded.network.wwanEnabled = false
        radios.service.network = null
        radios.service.bluetooth = null
        verify(!radios.service.available)
        radios.service.network = reloaded.network
        radios.service.bluetooth = reloaded.bluetooth
        verify(radios.service.toggle())
        compare([reloaded.network.enabled, reloaded.bluetooth.powered, reloaded.network.wwanEnabled],
            [false, true, true])
        verify(!radios.service.hasSnapshot)
    }

    function test_restoreCanRetryAfterPartialRejection(): void {
        const radios = createTemporaryObject(fixture, test)
        verify(radios.service.toggle())
        radios.network.rejectWwan = true
        verify(!radios.service.toggle())
        verify(radios.service.hasSnapshot)
        verify(radios.bluetooth.powered)
        verify(!radios.network.wwanEnabled)
        // The successful Bluetooth restore must not turn the next click into
        // a new request to disable the radios.
        radios.network.rejectWwan = false
        verify(!radios.service.pending)
        verify(radios.service.toggle())
        compare([radios.network.enabled, radios.bluetooth.powered, radios.network.wwanEnabled],
            [false, true, true])
        verify(!radios.service.hasSnapshot)
    }

    function test_rejectedEnableCanRetry(): void {
        const radios = createTemporaryObject(fixture, test)
        radios.bluetooth.reject = true
        radios.network.rejectWwan = true
        verify(!radios.service.toggle())
        verify(!radios.service.pending)
        verify(!radios.service.hasSnapshot)
        radios.bluetooth.reject = false
        radios.network.rejectWwan = false
        verify(radios.service.toggle())
        verify(radios.service.active)
    }

    function test_wwanRestoreWaitsForReadback(): void {
        const radios = createTemporaryObject(fixture, test)
        verify(radios.service.toggle())
        radios.network.deferWwan = true
        verify(radios.service.toggle())
        verify(radios.service.pending)
        verify(radios.service.hasSnapshot)
        radios.network.wwanEnabled = true
        verify(!radios.service.pending)
        verify(!radios.service.hasSnapshot)
    }
}
