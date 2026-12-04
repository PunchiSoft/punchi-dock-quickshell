// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

QtObject {
    id: root
    readonly property Native.AudioPreferences backend: Native.AudioPreferences {}
    readonly property bool osdVisible: backend.osdVisible
    readonly property bool osdWritable: backend.osdWritable
    readonly property bool boostEnabled: backend.boostEnabled
    readonly property bool boostWritable: backend.boostWritable
    function setOsdVisible(value: bool): bool { return backend.setOsdVisible(value) }
    function setBoostEnabled(value: bool): bool { return backend.setBoostEnabled(value) }
}
