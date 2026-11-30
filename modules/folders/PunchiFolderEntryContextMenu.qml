// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"

// Menu a folder row opens with the secondary button or the Menu key. It stays
// inside the popup surface, so the container keeps its focus and the outer popup
// does not treat the choice as a click outside, and it reuses the shared row,
// radius and focus ring of the popup family.
Item {
    id: root
    objectName: "folderEntryMenu"
    property Item anchorItem: null
    property string entryName: ""
    property url entryUrl: ""
    property string entryPath: ""
    property bool directory: false
    property bool motionEnabled: true
    property bool pointerEmphasis: true

    // Exactly one row paints an emphasis band. Real pointer motion hands it to
    // the pointer; a keyboard focus move hands it back to the keyboard, so a
    // focused row and another hovered row never light up together.
    property point lastPointerPosition: Qt.point(-1, -1)
    HoverHandler {
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x
                    && position.y === root.lastPointerPosition.y) return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }
    // Window.activeFocusItem is typed as a bare item, so read the focus reason
    // through an untyped helper the linter can follow.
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
    property bool copyAvailable: true
    // Injected by the container content. The file actions stay hidden when no
    // backend is available; the entry rows only call signals, so the content
    // owns every adapter call.
    property bool actionsAvailable: false
    property bool dolphinAvailable: false
    readonly property bool selectionActive: root.selectionCount > 0
    property int selectionCount: 0
    property bool canPaste: false
    readonly property bool localEntry: String(root.entryUrl.toString()).startsWith("file://")
    readonly property PunchiPopupMetrics metrics: PunchiPopupMetrics {}
    signal openLocationRequested()
    signal copyPathRequested()
    signal newWindowRequested()
    signal revealRequested()
    signal newFolderRequested()
    signal renameRequested()
    signal selectionMenuRequested()
    signal pasteRequested()
    signal propertiesRequested()
    anchors.fill: parent
    visible: false
    z: 10
    Accessible.name: root.entryName
    function open(anchor: Item): void {
        if (!anchor) return
        root.anchorItem = anchor
        root.visible = true
        // Place the card before the caller can click it. The focus transfer
        // waits one turn so the popup's own opening focus pass does not take it
        // back, but a pointer press must already hit the row it sees.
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
            if (!root.visible || !anchor) return
            openLocationRow.forceActiveFocus(Qt.MouseFocusReason)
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
                id: openLocationRow
                objectName: "folderEntryOpenLocation"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                text: qsTr("Open in File Manager")
                icon.name: "folder-open"
                onClicked: {
                    root.openLocationRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntryNewWindow"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.dolphinAvailable
                text: qsTr("New Window in Dolphin")
                icon.name: "window-new"
                onClicked: {
                    root.newWindowRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntryReveal"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.dolphinAvailable && root.localEntry
                text: qsTr("Reveal in Dolphin")
                icon.name: "folder-open"
                onClicked: {
                    root.revealRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntryNewFolder"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.actionsAvailable
                text: qsTr("New Folder…")
                icon.name: "folder-new"
                onClicked: {
                    root.newFolderRequested()
                    root.close()
                }
            }




            PunchiPopupActionRow {
                objectName: "folderEntryRename"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.actionsAvailable && root.localEntry
                text: qsTr("Rename…")
                icon.name: "edit-rename"
                onClicked: {
                    root.renameRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntrySelectionActions"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.selectionActive && root.actionsAvailable
                text: qsTr("Selected Items…")
                icon.name: "edit-select-all"
                submenu: true
                onClicked: {
                    root.selectionMenuRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntryPaste"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.canPaste
                text: qsTr("Paste")
                icon.name: "edit-paste"
                onClicked: {
                    root.pasteRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                objectName: "folderEntryProperties"
                pointerEmphasis: root.pointerEmphasis
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                visible: root.actionsAvailable && root.localEntry
                text: qsTr("Properties")
                icon.name: "document-properties"
                onClicked: {
                    root.propertiesRequested()
                    root.close()
                }
            }
            PunchiPopupActionRow {
                pointerEmphasis: root.pointerEmphasis
                objectName: "folderEntryCopyPath"
                Layout.fillWidth: true
                motionEnabled: root.motionEnabled
                enabled: root.copyAvailable && root.entryPath.length > 0
                text: qsTr("Copy Path")
                icon.name: "edit-copy"
                onClicked: {
                    root.copyPathRequested()
                    root.close()
                }
            }
        }
    }
}
