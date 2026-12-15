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

    function test_manualRadioChangeStartsFreshCycleOnNextActivation(): void {
        const radios = createTemporaryObject(fixture, test)
        radios.network.enabled = false
        radios.network.wwanEnabled = false
        radios.bluetooth.powered = true

        // Engage Airplane Mode (snapshots Bluetooth ON).
        verify(radios.service.toggle())
        verify(radios.service.active)
        verify(radios.service.hasSnapshot)

        // User turns Wi-Fi on externally: Airplane Mode is now off.
        radios.network.enabled = true
        verify(!radios.service.active)

        // New cycle must snapshot current radios (Wi-Fi ON, Bluetooth OFF).
        verify(radios.service.toggle())
        verify(radios.service.active)
        verify(!radios.network.enabled)

        // Disabling Airplane Mode restores Wi-Fi alone, not obsolete Bluetooth.
        verify(radios.service.toggle())
        compare([radios.network.enabled, radios.bluetooth.powered, radios.network.wwanEnabled],
            [true, false, false])
        verify(!radios.service.hasSnapshot)
    }

    function test_persistentRestoreRejectionReleasesNextActivationCycle(): void {
        const radios = createTemporaryObject(fixture, test)
        radios.network.enabled = false
        radios.bluetooth.powered = true
        radios.network.wwanEnabled = true

        verify(radios.service.toggle())
        verify(radios.service.active)

        radios.network.rejectWwan = true
        // First restore attempt restores Bluetooth, WWAN fails -> 1 explicit retry kept.
        verify(!radios.service.toggle())
        verify(radios.bluetooth.powered)
        verify(!radios.network.wwanEnabled)
        verify(radios.service.hasSnapshot)

        // Explicit retry fails again -> abandon stale restore so next click starts fresh.
        verify(!radios.service.toggle())
        verify(radios.bluetooth.powered)
        verify(!radios.network.wwanEnabled)
        verify(!radios.service.hasSnapshot)

        // Next click initiates a fresh activation cycle from observed radios (Bluetooth ON).
        verify(radios.service.toggle())
        verify(radios.service.active)
        verify(!radios.bluetooth.powered)
        verify(radios.service.hasSnapshot)

        // Disabling restores only Bluetooth without tripping on rejected WWAN.
        verify(radios.service.toggle())
        compare([radios.network.enabled, radios.bluetooth.powered, radios.network.wwanEnabled],
            [false, true, false])
        verify(!radios.service.hasSnapshot)
    }

    function test_confirmationTimeoutAndLateReadback(): void {
        const radios = createTemporaryObject(fixture, test)
        radios.service.confirmationTimer.interval = 40
        radios.network.deferWwan = true

        // Delayed WWAN activation times out without dropping snapshot; late readback settles.
        verify(radios.service.toggle())
        verify(radios.service.pending)
        tryCompare(radios.service, "pending", false, 500)
        verify(radios.service.hasSnapshot)
        radios.network.wwanEnabled = false
        verify(radios.service.active)

        // Delayed WWAN restore times out without dropping snapshot; late readback finishes restore.
        verify(radios.service.toggle())
        verify(radios.service.pending)
        tryCompare(radios.service, "pending", false, 500)
        verify(radios.service.hasSnapshot)
        radios.network.wwanEnabled = true
        verify(!radios.service.hasSnapshot)
        verify(!radios.service.restoreRequested)
    }

    function test_hardwareBlocksAreRespected(): void {
        const radios = createTemporaryObject(fixture, test)
        radios.network.enabled = true
        radios.network.hardwareEnabled = false
        radios.network.wwanEnabled = false
        radios.bluetooth.powered = true
        radios.bluetooth.blocked = true

        verify(!radios.service.toggle())
        verify(radios.network.enabled)
        verify(radios.bluetooth.powered)
        verify(!radios.service.hasSnapshot)
    }
}
