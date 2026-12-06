// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// Vertical ScrollBar exposing right-edge clearance when its Flickable overflows
// so row buttons, switches, and state labels never collide with the track.
ScrollBar {
    id: root
    readonly property Flickable flickable: parent as Flickable
    readonly property bool needed: (root.flickable !== null
            && root.flickable.contentHeight > root.flickable.height + 1)
        || (root.visible && root.size < 1.0)
    readonly property real barWidth: root.implicitWidth
    readonly property real clearance: root.needed && root.barWidth > 0
        ? root.barWidth + Kirigami.Units.smallSpacing : 0
}
