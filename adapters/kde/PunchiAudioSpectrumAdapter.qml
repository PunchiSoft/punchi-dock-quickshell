// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Punchi.Kde as Native

Item {
    id: root
    property bool active: false
    readonly property bool available: control.available
    readonly property bool capturing: control.active
    readonly property var levels: control.levels

    visible: false
    Native.AudioSpectrumControl {
        id: control
        enabled: root.active
    }
}
