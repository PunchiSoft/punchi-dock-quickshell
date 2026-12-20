// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over the passive sysfs keyboard lock monitor and input links.
QtObject {
    id: root
    property bool active: false
    signal lockToggled(string kind, bool enabled)
    readonly property Native.KeyboardLocksControl control: Native.KeyboardLocksControl {
        active: root.active
        onLockToggled: (kind, enabled) => root.lockToggled(kind, enabled)
    }
    readonly property bool available: control.available
    readonly property bool capsLock: control.capsLock
    readonly property bool numLock: control.numLock
    readonly property bool anyLockOn: control.anyLockOn
    readonly property string badgeText: control.badgeText
    readonly property string statusText: control.statusText
    readonly property string inputMethodName: control.inputMethodName
    readonly property bool inputMethodConfigAvailable: control.inputMethodConfigAvailable
    readonly property bool accessibilitySettingsAvailable: control.accessibilitySettingsAvailable
    readonly property bool keyboardSettingsAvailable: control.keyboardSettingsAvailable

    function refresh(): void { control.refresh() }
    function openInputMethodSettings(): bool { return control.openInputMethodSettings() }
    function openAccessibilitySettings(): bool { return control.openAccessibilitySettings() }
    function openKeyboardSettings(): bool { return control.openKeyboardSettings() }
}
