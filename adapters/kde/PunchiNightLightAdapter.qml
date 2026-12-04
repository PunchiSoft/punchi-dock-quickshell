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
    readonly property int currentTemperature: root.control.currentTemperature
    readonly property int targetTemperature: root.control.targetTemperature
    function refresh(): void { root.control.refresh() }
    function setInhibited(inhibit: bool): bool { return root.control.setInhibited(inhibit) }
}
