// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiNativeLists.js" as PunchiNativeLists

// Reactive service facade over KWin's org.kde.KeyboardLayouts D-Bus adapter.
QtObject {
    id: root
    property var provider: null

    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property var layouts: root.provider
        ? PunchiNativeLists.toArray(root.provider.layouts) : []
    readonly property int layoutCount: root.provider && root.provider.layoutCount !== undefined
        ? Number(root.provider.layoutCount) : root.layouts.length
    readonly property bool hasMultipleLayouts: root.layoutCount > 1
    readonly property int currentIndex: root.provider && root.provider.currentIndex !== undefined
        ? Number(root.provider.currentIndex) : -1
    readonly property string currentShortName: root.provider && root.provider.currentShortName
        ? String(root.provider.currentShortName) : ""
    readonly property string currentDisplayName: root.provider && root.provider.currentDisplayName
        ? String(root.provider.currentDisplayName) : ""
    readonly property string currentLongName: root.provider && root.provider.currentLongName
        ? String(root.provider.currentLongName) : ""

    function refresh(): void {
        if (root.provider && typeof root.provider.refresh === "function")
            root.provider.refresh()
    }
    function setLayout(index: int): bool {
        return !!(root.provider && typeof root.provider.setLayout === "function"
            && root.provider.setLayout(index))
    }
    function switchToNextLayout(): bool {
        return !!(root.provider && typeof root.provider.switchToNextLayout === "function"
            && root.provider.switchToNextLayout())
    }
    function switchToPreviousLayout(): bool {
        return !!(root.provider && typeof root.provider.switchToPreviousLayout === "function"
            && root.provider.switchToPreviousLayout())
    }
}
