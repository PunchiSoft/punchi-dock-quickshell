// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Klipper keeps the history, search, previews and clipboard ownership.
QtObject {
    id: root
    property bool active: false
    readonly property Native.ClipboardControl control: Native.ClipboardControl { active: root.active }
    readonly property bool available: control.available
    readonly property string lastError: control.lastError
    function open(): bool { return control.open() }
}
