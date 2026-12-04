// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../config/PunchiControlCenterItems.js" as LegacyItems

GridLayout {
    id: root
    property var entries: []
    property var omittedEntries: ({})
    property var itemModes: ({})
    property bool showAll: false
    signal entryRequested(string id, Item anchor)
    objectName: "controlCenterTiles"
    columns: Math.max(1, Math.floor((width + columnSpacing)
        / (Kirigami.Units.gridUnit * 5 + columnSpacing)))
    columnSpacing: Kirigami.Units.smallSpacing
    rowSpacing: Kirigami.Units.smallSpacing
    Repeater {
        model: ["dnd", "storage", "clipboard", "energy"]
        delegate: Button {
            id: tile
            required property string modelData
            readonly property var entry: root.entries.find(item => item.id === tile.modelData)
            objectName: "controlCenterTile-" + modelData
            visible: (LegacyItems.forced(root.itemModes, root.showAll, modelData)
                    || !root.omittedEntries[modelData])
                && LegacyItems.visible(root.itemModes, root.showAll, modelData, true)
            enabled: !entry || entry.enabled !== false
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
            Layout.preferredHeight: Kirigami.Units.gridUnit * 4
            readonly property string label: entry ? entry.text : ""
            Accessible.name: label
            onClicked: root.entryRequested(modelData, tile)
            contentItem: ColumnLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: tile.entry ? tile.entry.icon : ""
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    Layout.alignment: Qt.AlignHCenter
                    Accessible.ignored: true
                }
                Label {
                    text: tile.label
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                    font: tile.font
                }
            }
        }
    }
}
