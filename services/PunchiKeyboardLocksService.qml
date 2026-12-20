// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive service facade over the keyboard lock and input-method adapter.
QtObject {
    id: root
    property var provider: null
    signal lockToggled(string kind, bool enabled)
    readonly property Connections providerEvents: Connections {
        target: root.provider
        ignoreUnknownSignals: true
        function onLockToggled(kind, enabled) {
            root.lockToggled(kind, enabled)
        }
    }

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property bool capsLock: !!(root.provider && root.provider.capsLock)
    readonly property bool numLock: !!(root.provider && root.provider.numLock)
    readonly property bool anyLockOn: !!(root.provider && root.provider.anyLockOn)
    readonly property string badgeText: root.provider && root.provider.badgeText
        ? String(root.provider.badgeText) : ""
    readonly property string statusText: root.provider && root.provider.statusText
        ? String(root.provider.statusText) : ""
    readonly property string inputMethodName: root.provider && root.provider.inputMethodName
        ? String(root.provider.inputMethodName) : ""
    readonly property bool inputMethodConfigAvailable: !!(root.provider && root.provider.inputMethodConfigAvailable)
    readonly property bool accessibilitySettingsAvailable: !!(root.provider && root.provider.accessibilitySettingsAvailable)
    readonly property bool keyboardSettingsAvailable: !!(root.provider && root.provider.keyboardSettingsAvailable)

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function openInputMethodSettings(): bool {
        return !!(root.provider && typeof root.provider.openInputMethodSettings === "function"
            && root.provider.openInputMethodSettings())
    }
    function openAccessibilitySettings(): bool {
        return !!(root.provider && typeof root.provider.openAccessibilitySettings === "function"
            && root.provider.openAccessibilitySettings())
    }
    function openKeyboardSettings(): bool {
        return !!(root.provider && typeof root.provider.openKeyboardSettings === "function"
            && root.provider.openKeyboardSettings())
    }
}
