// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../../components"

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
    ScrollBar.vertical: PunchiVerticalScrollBar {
        id: verticalScrollBar
        objectName: "audioScrollBar-" + root.kind
    }
    readonly property alias scrollBarNeeded: verticalScrollBar.needed
    readonly property alias scrollBarClearance: verticalScrollBar.clearance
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
