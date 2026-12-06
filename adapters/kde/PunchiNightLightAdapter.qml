// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// KWin Night Light boundary.
QtObject {
    id: root
    property bool active: false
    readonly property Native.NightLightControl control: Native.NightLightControl {
        monitoring: root.active
    }
    readonly property bool available: root.control.available
    readonly property bool enabled: root.control.enabled
    readonly property bool running: root.control.running
    readonly property bool inhibited: root.control.inhibited
    readonly property bool busy: root.control.busy
    readonly property int currentTemperature: root.control.currentTemperature
    readonly property int targetTemperature: root.control.targetTemperature
    readonly property int strength: root.control.strength
    readonly property int mode: root.control.mode
    function refresh(): void { root.control.refresh() }
    function setEnabled(enabled: bool): bool { return root.control.setEnabled(enabled) }
    function setMode(mode: int): bool { return root.control.setMode(mode) }
    function setInhibited(inhibit: bool): bool { return root.control.setInhibited(inhibit) }
    function previewStrength(strength: int): bool { return root.control.previewStrength(strength) }
    function setStrength(strength: int): bool { return root.control.setStrength(strength) }
    function stopPreview(): void { root.control.stopPreview() }
}
