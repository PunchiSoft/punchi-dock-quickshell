// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// PowerDevil keyboard backlight boundary.
QtObject {
    id: root
    property bool active: false
    readonly property Native.KeyboardBrightnessControl control: Native.KeyboardBrightnessControl {
        monitoring: root.active
    }
    readonly property bool available: root.control.available
    readonly property int brightness: root.control.brightness
    readonly property int maxBrightness: root.control.maxBrightness
    readonly property int percent: root.control.percent
    function refresh(): void { root.control.refresh() }
    function setPercent(value: int): bool { return root.control.setPercent(value) }
}
