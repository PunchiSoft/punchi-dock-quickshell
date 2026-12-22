// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../services"
import "../../config"

ColumnLayout {
    id: root
    required property PunchiShellSettings settings
    property var applicationCatalog: null
    property var applicationController: null
    property int orderRevision: 0
    property bool addingItem: false
    // The details pane sits beside the list when the page is wide enough and
    // stacks below it in a narrow window.
    readonly property bool wide: width >= Kirigami.Units.gridUnit * 34
    readonly property var selectedEntry: {
        const revision = root.orderRevision
        const id = editor.selectedAppId
        for (let row = 0; id.length > 0 && row < entries.count; ++row) {
            const entry = entries.get(row)
            if (entry && entry.appId === id) return entry
        }
        return null
    }
    readonly property string detailsTitle: {
        if (root.selectedEntry) return String(root.selectedEntry.title || "")
        if (root.selectedContainer) return String(root.selectedContainer.title || "")
        if (editor.selectedAppId === "item:trash") return qsTr("Trash")
        return ""
    }
    readonly property string detailsIcon: {
        if (root.selectedEntry) return String(root.selectedEntry.iconName || "application-x-executable")
        if (root.selectedContainer) return String(root.selectedContainer.icon || "folder")
        if (editor.selectedAppId === "item:trash") return "user-trash"
        return "application-x-executable"
    }
    function focusFirst(): void { addButton.forceActiveFocus(Qt.OtherFocusReason) }
    function clearSelection(): void { editor.clearSelection() }
    spacing: Kirigami.Units.largeSpacing
    PunchiPinnedItemsEditService { id: editor; settings: root.settings }
    // Folder containers: the selected item may point at a folder on disk. An
    // empty path is one of the built-in Home or Downloads folders.
    readonly property var selectedContainer: root.settings.container(editor.selectedAppId)
    function localPath(url): string {
        return decodeURIComponent(String(url).replace(/^file:\/\//, ""))
    }
    function folderName(path: string): string {
        const parts = String(path).replace(/\/+$/, "").split("/")
        const name = parts.length > 0 ? parts[parts.length - 1] : ""
        return name.length > 0 ? name : qsTr("Folder")
    }
    function beginAddItem(): void {
        if (!applicationController) return
        applicationController.begin()
        addPage.itemType = "application"
        addPage.containerPath = ""
        addPage.containerTitle = qsTr("Folder")
        addPage.containerIcon = "folder"
        addPage.containerLayout = "grid"
        addPage.containerHiddenEntries = []
        addingItem = true
        Qt.callLater(addPage.focusFirst)
    }
    // Discard clears the draft but keeps the page open, so the user can start
    // over without leaving the editor.
    function resetAddDraft(focusForm: bool): void {
        if (applicationController) applicationController.cancel()
        addPage.itemType = "application"
        addPage.containerPath = ""
        addPage.containerTitle = qsTr("Folder")
        addPage.containerIcon = "folder"
        addPage.containerLayout = "grid"
        addPage.containerHiddenEntries = []
        if (focusForm) Qt.callLater(addPage.focusFirst)
    }
    function cancelAddItem(restoreFocus: bool): void {
        // Leave the editor first: the draft reset must never keep the page on
        // screen if one of its bindings fails.
        addingItem = false
        resetAddDraft(false)
        if (restoreFocus) Qt.callLater(addButton.forceActiveFocus)
    }
    function acceptAddItem(): void {
        let accepted = false
        if (addPage.itemType === "application") accepted = applicationController.accept()
        else if (addPage.itemType === "container") accepted = pinContainer(addPage.containerPath,
            addPage.containerTitle, addPage.containerIcon, addPage.containerLayout,
            addPage.containerHiddenEntries)
        else if (addPage.itemType === "trash") accepted = pinTrash()
        if (!accepted) return
        if (addPage.itemType !== "application") applicationController.cancel()
        addingItem = false
        addPage.containerPath = ""
        addPage.containerTitle = qsTr("Folder")
        addPage.containerIcon = "folder"
        Qt.callLater(focusFirst)
    }
    function pinContainer(path: string, title: var, icon: var, layout: var, hiddenEntries: var): bool {
        const containerTitle = title && String(title).trim().length > 0
            ? String(title).trim() : root.folderName(path)
        const containerIcon = icon && String(icon).trim().length > 0
            ? String(icon).trim() : "folder"
        const id = root.settings.addContainer(path, containerTitle, containerIcon, layout || "grid")
        if (id.length === 0) return false
        // addPinnedId owns the limit and the Trash-last order; roll the
        // descriptor back if the pin cannot be added.
        if (!root.settings.addPinnedId(id)) {
            root.settings.removeContainer(id)
            return false
        }
        if (hiddenEntries && hiddenEntries.length > 0)
            root.settings.setContainerHiddenEntries(id, hiddenEntries)
        editor.select(id)
        return true
    }
    function pinTrash(): bool {
        if (!root.settings.addPinnedId("item:trash")) return false
        editor.select("item:trash")
        return true
    }
    RowLayout {
        objectName: "dockItemToolbar"
        Layout.fillWidth: true
        Button {
            id: addButton
            objectName: "addDockItem"
            text: qsTr("Add Item")
            icon.name: "list-add"
            enabled: !root.addingItem
            onClicked: root.beginAddItem()
        }
        ToolButton {
            objectName: "configureDockItem"
            text: qsTr("Configure item")
            icon.name: "configure"
            display: AbstractButton.IconOnly
            enabled: !root.addingItem && root.selectedContainer !== null
            Accessible.name: text
            ToolTip.text: text
            ToolTip.visible: hovered || activeFocus
            ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: detailsPanel.focusContainerControl()
        }
        ToolButton {
            objectName: "moveDockItemUp"
            text: qsTr("Move up")
            icon.name: "go-up"
            display: AbstractButton.IconOnly
            enabled: !root.addingItem && editor.canMoveUp && items.currentIndex >= 0
            Accessible.name: text
            ToolTip.text: text
            ToolTip.visible: hovered || activeFocus
            ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: editor.move(-1)
        }
        ToolButton {
            objectName: "moveDockItemDown"
            text: qsTr("Move down")
            icon.name: "go-down"
            display: AbstractButton.IconOnly
            enabled: !root.addingItem && editor.canMoveDown && items.currentIndex >= 0
            Accessible.name: text
            ToolTip.text: text
            ToolTip.visible: hovered || activeFocus
            ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: editor.move(1)
        }
        ToolButton {
            objectName: "removeDockItem"
            text: qsTr("Remove from Dock")
            icon.name: "edit-delete"
            display: AbstractButton.IconOnly
            enabled: !root.addingItem && editor.canRemove
            Accessible.name: text
            ToolTip.text: text
            ToolTip.visible: hovered || activeFocus
            ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: editor.removeSelected()
        }
        Item { Layout.fillWidth: true }
    }
    PunchiPinnedApplications { id: entries; catalog: root.applicationCatalog
        pinnedIds: root.settings.pinnedIds; iconOverrides: root.settings.iconOverrides }
    Connections {
        target: entries
        function onRowsMoved() { root.orderRevision++ }
        function onRowsInserted() { root.orderRevision++ }
        function onRowsRemoved() { root.orderRevision++ }
        function onModelReset() { root.orderRevision++ }
        function onDataChanged() { root.orderRevision++ }
    }
    StackLayout {
        id: itemsContent
        objectName: "itemsContent"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        currentIndex: root.addingItem ? 1 : 0
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.largeSpacing
            GridLayout {
                objectName: "itemsContentLayout"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                columns: root.wide ? 2 : 1
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.largeSpacing
                PunchiSettingsCardFrame {
                    objectName: "settingsListFrame"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: root.wide ? 0 : Kirigami.Units.gridUnit * 8
                    // Keep the list compact in the side-by-side layout so the
                    // contextual pane gets the remaining width. When the pane
                    // stacks below, the list may use the full page width.
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 17
                    Layout.maximumWidth: root.wide
                        ? Kirigami.Units.gridUnit * 17 : Number.POSITIVE_INFINITY
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 10
                    // The system widget style paints its own scrollbar groove
                    // inside this view; keep that groove off the rounded frame
                    // border instead of tracing a second vertical rule.
                    ScrollView {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.mediumSpacing
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ListView {
                            id: items
                            objectName: "settingsDockItems"
                            model: entries
                            activeFocusOnTab: true
                            Accessible.name: qsTr("Dock items")
                            currentIndex: {
                                const revision = root.orderRevision
                                const pinnedIds = root.settings.pinnedIds
                                for (let row = 0; row < entries.count; ++row)
                                    if (entries.get(row).appId === editor.selectedAppId) return row
                                return -1
                            }
                            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                            // A model move can briefly leave the view's cursor at its old row.
                            // Keyboard intent follows the editor's selected application identity.
                            Keys.onUpPressed: if (count > 0) editor.select(entries.get(Math.max(0, editor.selectedIndex - 1)).appId)
                            Keys.onDownPressed: if (count > 0) editor.select(entries.get(Math.min(count - 1, editor.selectedIndex + 1)).appId)
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: PunchiApplicationListRow {
                                required property int index
                                required property string appId
                                required property string title
                                required iconName
                                objectName: "configuredItem-" + appId
                                width: ListView.view.width
                                text: title
                                rowIndex: index
                                selectionActive: editor.selectedAppId.length > 0
                                highlighted: editor.selectedAppId === appId
                                onClicked: editor.select(appId)
                                Keys.onReturnPressed: editor.select(appId)
                            }
                        }
                    }
                }
                PunchiDockItemDetailsPanel {
                    id: detailsPanel
                    Layout.fillWidth: true
                    // The pane scrolls its controls, so stacked under the list it
                    // shares the height instead of pushing the list to nothing.
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 8
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 17
                    itemId: editor.selectedAppId
                    itemTitle: root.detailsTitle
                    itemIconName: root.detailsIcon
                    containerSelected: root.selectedContainer !== null
                    containerPath: root.selectedContainer ? String(root.selectedContainer.path) : ""
                    fanAvailable: root.settings.fanSupported
                    browseSubfolders: root.settings.containerBrowseSubfolders(editor.selectedAppId)
                    memoryMode: root.settings.containerMemoryMode(editor.selectedAppId)
                    hiddenEntries: editor.selectedAppId.length > 0
                        ? root.settings.containerHiddenEntries(editor.selectedAppId) : []
                    containerLayout: root.selectedContainer
                        ? root.settings.effectiveContainerLayout(editor.selectedAppId) : "grid"
                    onChooseFolderRequested: folderDialog.open()
                    onLayoutSelected: function(layout) {
                        root.settings.setContainerLayout(editor.selectedAppId, layout)
                    }
                    onBrowseSubfoldersSelected: function(enabled) {
                        root.settings.setContainerBrowseSubfolders(editor.selectedAppId, enabled)
                    }
                    onMemoryModeSelected: function(mode) {
                        root.settings.setContainerMemoryMode(editor.selectedAppId, mode)
                    }
                    onHiddenEntriesSelected: function(names) {
                        root.settings.setContainerHiddenEntries(editor.selectedAppId, names)
                    }
                }
            }
            FolderDialog {
                id: folderDialog
                title: qsTr("Choose folder")
                onAccepted: {
                    const path = root.localPath(selectedFolder)
                    root.settings.setContainerPath(editor.selectedAppId, path)
                }
            }
        }
        PunchiAddDockItemPage {
            id: addPage
            controller: root.applicationController
            settings: root.settings
            onSearchRequested: function(text) { root.applicationController.search(text) }
            onSelectionRequested: function(appId) { root.applicationController.select(appId) }
            onIconRequested: function(iconName) { root.applicationController.chooseIcon(iconName) }
            onAddRequested: root.acceptAddItem()
            onDiscardRequested: root.resetAddDraft(true)
            onCancelRequested: root.cancelAddItem(true)
        }
    }
}
