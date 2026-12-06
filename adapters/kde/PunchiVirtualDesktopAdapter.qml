// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Punchi.Kde as Native

Item {
    id: root
    property bool active: false
    readonly property bool available: control.available
    readonly property var desktops: control.desktops
    readonly property string currentDesktopId: control.currentDesktopId
    readonly property int desktopRows: control.desktopRows
    readonly property bool busy: control.busy
    readonly property string lastError: control.lastError

    function refresh(): void { control.refresh() }
    function switchDesktop(id: string): bool { return control.switchDesktop(id) }
    function createDesktop(name: string): bool { return control.createDesktop(name) }
    function removeDesktop(id: string): bool { return control.removeDesktop(id) }
    function renameDesktop(id: string, name: string): bool { return control.renameDesktop(id, name) }

    visible: false
    Native.VirtualDesktopControl {
        id: control
        active: root.active
    }
}
