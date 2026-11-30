// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// Batch actions for the durable folder selection. It is a second in-popup
// layer, not a nested Qt popup: the container keeps focus and the entry menu
// closes before this one opens.
Item {
    id: root
    objectName: "folderSelectionMenu"
    property Item anchorItem: null
    property bool motionEnabled: true
    property bool pointerEmphasis: true
    property bool actionsAvailable: false
    property bool arkAvailable: false
    property int selectionCount: 0
    property bool canPaste: false
    property int clipboardCount: 0
    readonly property PunchiPopupMetrics metrics: PunchiPopupMetrics {}
    signal copyRequested()
    signal cutRequested()
    signal pasteRequested()
    signal duplicateRequested()
    signal linkRequested()
    signal compressRequested()
    signal newFolderWithSelectionRequested()
    signal trashRequested()
    signal clearSelectionRequested()
    anchors.fill: parent
    visible: false
    z: 11
    HoverHandler {
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x
                    && position.y === root.lastPointerPosition.y) return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }
    property point lastPointerPosition: Qt.point(-1, -1)
    function focusReasonOf(item): int {
        return item ? item["focusReason"] : Qt.OtherFocusReason
    }
    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() {
            const item = root.Window.activeFocusItem
            if (!item) return
            let ancestor = item
            while (ancestor && ancestor !== root) ancestor = ancestor.parent
            if (!ancestor) return
            const reason = root.focusReasonOf(item)
            root.pointerEmphasis = reason !== Qt.TabFocusReason
                && reason !== Qt.BacktabFocusReason && reason !== Qt.ShortcutFocusReason
        }
    }
    function open(anchor: Item): void {
        if (!anchor) return
        root.anchorItem = anchor
        root.visible = true
        const point = anchor.mapToItem(root, 0, anchor.height)
        const cardWidth = Math.min(root.width - Kirigami.Units.smallSpacing * 2,
            column.implicitWidth + Kirigami.Units.smallSpacing * 2)
        const cardHeight = column.implicitHeight + Kirigami.Units.smallSpacing * 2
        card.x = Math.max(Kirigami.Units.smallSpacing,
            Math.min(root.width - cardWidth - Kirigami.Units.smallSpacing, point.x))
        card.y = Math.max(Kirigami.Units.smallSpacing,
            Math.min(root.height - cardHeight - Kirigami.Units.smallSpacing,
                point.y + Kirigami.Units.smallSpacing))
        Qt.callLater(function() {
            if (root.visible && copyRow.visible) copyRow.forceActiveFocus(Qt.MouseFocusReason)
        })
    }
    function close(): void {
        const anchor = root.anchorItem
        root.visible = false
        root.anchorItem = null
        if (anchor && anchor.visible) anchor.forceActiveFocus(Qt.PopupFocusReason)
    }
    Keys.onEscapePressed: root.close()
    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }
    Item {
        id: card
        width: Math.min(root.width - Kirigami.Units.smallSpacing * 2,
            column.implicitWidth + Kirigami.Units.smallSpacing * 2)
        height: column.implicitHeight + Kirigami.Units.smallSpacing * 2
        Rectangle {
            anchors.fill: parent
            radius: root.metrics.rowRadius
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.98)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
        }
        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: 0
            PunchiPopupActionRow {
                id: copyRow
                objectName: "folderSelectionCopy"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Copy")
                icon.name: "edit-copy"
                onClicked: { root.copyRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionCut"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Cut")
                icon.name: "edit-cut"
                onClicked: { root.cutRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionPaste"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.canPaste
                text: qsTr("Paste")
                icon.name: "edit-paste"
                onClicked: { root.pasteRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionDuplicate"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Duplicate")
                icon.name: "edit-copy"
                onClicked: { root.duplicateRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionLink"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Create Link")
                icon.name: "insert-link"
                onClicked: { root.linkRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionCompress"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0 && root.arkAvailable
                text: qsTr("Compress…")
                icon.name: "archive-insert"
                onClicked: { root.compressRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionNewFolder"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("New Folder with Selection…")
                icon.name: "folder-new"
                onClicked: { root.newFolderWithSelectionRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionTrash"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Move to Trash…")
                icon.name: "user-trash"
                onClicked: { root.trashRequested(); root.close() }
            }
            PunchiPopupActionRow {
                objectName: "folderSelectionClear"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionCount > 0
                text: qsTr("Clear Selection")
                icon.name: "edit-clear"
                onClicked: { root.clearSelectionRequested(); root.close() }
            }
        }
    }
}
