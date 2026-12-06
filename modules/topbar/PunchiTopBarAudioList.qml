// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

ListView {
    id: root
    property var control: null
    property int kind: 0
    objectName: "audioObjectList-" + kind
    clip: true
    reuseItems: true
    cacheBuffer: 0
    boundsBehavior: Flickable.StopAtBounds
    spacing: Kirigami.Units.smallSpacing
    ScrollBar.vertical: ScrollBar {
        id: verticalScrollBar
        objectName: "audioScrollBar-" + root.kind
    }
    readonly property bool scrollBarNeeded: root.contentHeight > root.height + 1
        || (verticalScrollBar.visible && verticalScrollBar.size < 1.0)
    readonly property real scrollBarWidth: Math.max(verticalScrollBar.width, verticalScrollBar.implicitWidth)
    readonly property real scrollBarClearance: root.scrollBarNeeded && root.scrollBarWidth > 0
        ? root.scrollBarWidth + Kirigami.Units.smallSpacing : 0
    Accessible.role: Accessible.List
    delegate: PunchiTopBarAudioRow {
        required property var model
        required property int index
        objectName: "audioObjectRow-" + root.kind + "-" + index
        width: Math.max(0, root.width - root.scrollBarClearance)
        height: implicitHeight
        kind: root.kind
        control: root.control
        audioObject: model.PulseObject || null
        label: {
            if (root.kind < 2) return String(model.Description || model.Name || "")
            const client = model.Client
            const name = String(client && client.name ? client.name : model.Name || "")
            const properties = model.Properties || {}
            const media = String(properties["media.name"] || "")
            return media && media !== name ? name + " · " + media : name
        }
        iconName: String(model.IconName || (root.kind === 1 || root.kind === 3
            ? "microphone-sensitivity-high" : "audio-volume-high"))
    }
}
