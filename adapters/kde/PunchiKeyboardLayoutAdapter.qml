// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

// Adapter boundary over KWin's org.kde.keyboard (/Layouts, org.kde.KeyboardLayouts)
// D-Bus service. Keeps layout listing and switching native without shell calls.
QtObject {
    id: root
    property bool active: false
    readonly property Native.KeyboardLayoutControl control: Native.KeyboardLayoutControl {
        active: root.active
    }
    readonly property bool available: control.available
    readonly property var layouts: control.layouts
    readonly property int layoutCount: control.layoutCount
    readonly property int currentIndex: control.currentIndex
    readonly property string currentShortName: control.currentShortName
    readonly property string currentDisplayName: control.currentDisplayName
    readonly property string currentLongName: control.currentLongName

    function refresh(): void { control.refresh() }
    function setLayout(index: int): bool { return control.setLayout(index) }
    function switchToNextLayout(): bool { return control.switchToNextLayout() }
    function switchToPreviousLayout(): bool { return control.switchToPreviousLayout() }
}
