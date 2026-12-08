// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Punchi.Kde as Native

QtObject {
    id: root

    readonly property Native.DesktopPeekControl control: Native.DesktopPeekControl {}
    readonly property bool available: control.available
    readonly property bool showingDesktop: control.showingDesktop
    readonly property bool pending: control.pending

    function toggle(): bool { return root.control.toggle() }
}
