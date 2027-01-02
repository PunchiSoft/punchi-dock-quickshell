// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import Punchi.Kde as Native

// Thin QML adapter around Native.AudioDeviceObserver so services never import
// Punchi.Kde directly.
QtObject {
    id: root
    property bool active: false
    readonly property Native.AudioDeviceObserver observer: Native.AudioDeviceObserver {
        active: root.active
    }
    readonly property bool available: observer.available
    readonly property var generation: observer.generation
    readonly property var routes: observer.routes
    readonly property string defaultSinkName: observer.defaultSinkName
    signal changed()
    readonly property Connections observerEvents: Connections {
        target: root.observer
        function onStateChanged() { root.changed() }
    }
}
