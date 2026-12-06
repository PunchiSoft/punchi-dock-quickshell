// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml

// Reactive service facade over the gated PipeWire audio spectrum monitor.
QtObject {
    id: root
    property var provider: null
    readonly property bool available: !!(root.provider && root.provider.available)
    readonly property bool active: !!(root.provider
        && (root.provider.capturing !== undefined ? root.provider.capturing : root.provider.active))
    readonly property var levels: root.provider && root.provider.levels
        ? root.provider.levels : []
}
