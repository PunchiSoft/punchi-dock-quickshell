// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Punchi.Kde as Native
import "../../components"
import "../../config"
import "../../components/PunchiEntryLayout.js" as PunchiEntryLayout

Item {
    id: root
    required property PunchiFolderNavigationController controller
    property string viewMode: "grid"
    property real maximumWidth: Kirigami.Units.gridUnit * 36
    property real maximumHeight: Kirigami.Units.gridUnit * 30
    // Presentation scale and one glyph per presentation, chosen in Settings.
    // The metrics object turns them into the row and cell sizes.
    property real popupScale: 1
    property int popupIconSize: 0
    property int popupListIconSize: 0
    property int popupFanIconSize: 0
    property string tailEdge: "bottom"
    property string dockEdge: "bottom"
    // Whether the popup that hosts this content is on screen, so the fan can
    // unfold only when it is going to be seen.
    property bool surfaceVisible: true
    // Whether the container enters the subfolders it lists. The owner binds the
    // controller to this value; the arc never enters them, because it is a leaf
    // and opens a directory where it lives.
    property bool browseSubfolders: true
    Binding {
        target: root.controller
        property: "browseSubfolders"
        value: root.browseSubfolders
    }
    property real pointerX: width / 2
    property real pointerY: height / 2
    property bool blurAvailable: false
    property bool reducedMotion: false
    property bool textShadow: true
    // Optional clipboard used by the entry menu. The popup owner may inject one
    // in tests; the default writes through the Quickshell clipboard.
    property var clipboardService: null
    // File actions service injected by the popup; null keeps the menu minimal.
    property var folderActions: null
    readonly property bool folderActionsAvailable: root.folderActions !== null
        && root.folderActions.available === true
    readonly property bool dolphinActionsAvailable: root.folderActions !== null
        && root.folderActions.dolphinAvailable === true
    readonly property bool arkActionAvailable: root.folderActions !== null
        && root.folderActions.arkAvailable === true
    // Raw KIO error text from the last action; empty after a success.
    property string actionError: ""
    // Pointer selection uses Ctrl/Shift, and Qt's ItemDelegate.clicked does not
    // forward mouse modifiers. Track the modifier keys as they are pressed while
    // the popup holds focus, then consult them in the row handlers.
    property bool controlHeld: false
    property bool shiftHeld: false
    Keys.onPressed: function(event) {
        root.controlHeld = (event.modifiers & Qt.ControlModifier) !== 0
        root.shiftHeld = (event.modifiers & Qt.ShiftModifier) !== 0
        if (root.controlHeld && event.key === Qt.Key_A) {
            root.controller.selectAll()
            event.accepted = true
        } else if (event.key === Qt.Key_Control) {
            root.controlHeld = true
        } else if (event.key === Qt.Key_Shift) {
            root.shiftHeld = true
        }
    }
    Keys.onReleased: function(event) {
        root.controlHeld = (event.key === Qt.Key_Control) ? false
            : (event.modifiers & Qt.ControlModifier) !== 0
        root.shiftHeld = (event.key === Qt.Key_Shift) ? false
            : (event.modifiers & Qt.ShiftModifier) !== 0
    }
    readonly property url folderLocation: root.controller.contents.location
    readonly property bool motionEnabled: !reducedMotion && Kirigami.Units.longDuration > 1
    readonly property PunchiPopupMetrics metrics: PunchiPopupMetrics {
        scale: root.popupScale
        iconSize: root.popupIconSize
        listBaseIconSize: root.popupListIconSize
        fanBaseIconSize: root.popupFanIconSize
    }
    readonly property bool fanMode: viewMode === "fan"
    readonly property real tailExtent: root.fanMode ? 0 : Kirigami.Units.largeSpacing
    readonly property real cornerRadius: Kirigami.Units.cornerRadius * 2
    signal closeRequested()
    signal viewRequested(string mode)
    property bool gridActionSelected: false
    property bool listActionSelected: false
    // Which emphasis owns the listing. The pointer owns it while it is over the
    // popup, so exactly one row ever paints a band; the keyboard takes it back on
    // the next key press.
    property bool pointerEmphasis: true
    property bool navigationFocusPending: false
    property point lastPointerPosition: Qt.point(-1, -1)
    // The file actions service reports one completion per accepted action.
    Connections {
        target: root.folderActions
        function onOperationFinished(operation, success, error) {
            if (success) {
                root.actionError = ""
                if (operation === "trash" || operation === "new-folder-selection")
                    root.controller.clearSelection()
                return
            }
            root.actionError = String(error || "")
            // The raw KIO message is already shown above; keep the journal line
            // at info level so an expected failure is not a warning.
            console.log("Punchi Dock Quickshell: folder action failed:", operation, error)
        }
    }
    HoverHandler {
        id: contentPointer
        // Real pointer motion hands the emphasis back to the pointer, so a move
        // inside the row the keyboard left does not keep the solid band; leaving
        // the popup does not, so the keyboard keeps marking its row.
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x
                    && position.y === root.lastPointerPosition.y) return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }
    // The model appends the location action to the listing, so every
    // presentation ends with the same way out of the popup.
    Native.FolderEntriesModel { id: entries; contents: root.controller.contents }
    FontMetrics { id: nameMetrics; font: Kirigami.Theme.defaultFont }
    // The popup never imports Quickshell itself: the dock injects the clipboard
    // service, and an absent one leaves Copy Path disabled.
    readonly property bool copyAvailable: root.clipboardService !== null
    readonly property real inset: Kirigami.Units.largeSpacing * 2
    readonly property int entryCount: root.controller.contents.count
    readonly property real gridIconSize: root.metrics.gridIconSize
    readonly property real cellWidth: root.metrics.gridCellWidth
    readonly property real cellHeight: root.metrics.gridCellHeight
    readonly property real listRowHeight: root.metrics.listRowHeight
    readonly property real detailRowHeight: root.metrics.detailRowHeight
    readonly property real rowHeight: root.viewMode === "detail" ? root.detailRowHeight : root.listRowHeight
    readonly property int maximumColumns: Math.max(1, Math.min(root.metrics.maximumGridColumns,
        Math.floor((root.maximumWidth - root.inset * 2 - root.metrics.indicatorGutter) / root.cellWidth)))
    readonly property real chromeHeight: root.fanMode ? 0
        : header.implicitHeight + root.inset * 2 + Kirigami.Units.largeSpacing
            + (actionErrorLabel.visible
                ? actionErrorLabel.implicitHeight + Kirigami.Units.smallSpacing : 0)
    // Height the arrangement may use. The ceiling keeps a usability floor, so a
    // surface shorter than the popup shows whole rows instead of a clipped one.
    readonly property real availableContentHeight: Math.max(0, root.maximumHeight - root.chromeHeight)
    readonly property var gridLayout: PunchiEntryLayout.arrangement(root.entryCount, root.maximumColumns,
        PunchiEntryLayout.rowCeiling(root.availableContentHeight, root.cellHeight))
    readonly property var listLayout: PunchiEntryLayout.singleColumnArrangement(root.entryCount,
        PunchiEntryLayout.rowCeiling(root.availableContentHeight, root.rowHeight))
    readonly property int columns: root.gridLayout.columns
    readonly property bool scrollRequired: root.fanMode ? false
        : root.viewMode === "grid" ? root.gridLayout.scrollRequired : root.listLayout.scrollRequired
    // The strip the indicator paints in exists only while the content scrolls,
    // so the surface collapses back to its content and no row runs under the
    // thumb.
    readonly property real scrollGutter: root.scrollRequired ? root.metrics.indicatorGutter : 0
    readonly property real contentHeight: root.viewMode === "grid"
        ? root.gridLayout.visibleRows * root.cellHeight
        : root.listLayout.visibleRows * root.rowHeight
    // Width the listing asks for. Reading the revision re-measures the names when
    // an entry is renamed or the listing changes without changing its count. The
    // name is capped at the resting width a row paints, and the chevron column is
    // reserved only when a navigable directory will show it, so the surface never
    // grows past what its rows can use.
    readonly property real listNaturalWidth: {
        const revision = root.controller.contents.revision
        if (revision < 0) return 0
        let widest = 0
        let navigable = false
        for (let index = 0; index < root.entryCount; ++index) {
            const entry = root.controller.contents.get(index)
            widest = Math.max(widest, nameMetrics.advanceWidth(String(entry.entryName || "")))
            if (entry.directory && !entry.locationAction) navigable = true
        }
        const chevron = navigable && root.browseSubfolders
            ? Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing : 0
        return Math.min(widest, root.metrics.maximumRestingNameWidth) + chevron
            + root.metrics.listIconSize + Kirigami.Units.largeSpacing * 4
    }
    // Height the fan may use.
    readonly property real fanMaximumContentHeight: Math.max(0, root.maximumHeight - root.chromeHeight)
    // Centre of the glyph on the row that faces the panel, in this item's
    // coordinates.
    readonly property real fanOriginIconCenterX: fan.baseIconX + fan.iconSize / 2
    readonly property real fanContentHeight: Math.max(0,
        Math.min(root.fanMaximumContentHeight, fan.implicitHeight))
    implicitWidth: root.fanMode
        ? Math.min(root.maximumWidth, fan.implicitWidth)
        : Math.min(root.maximumWidth, Math.max(Kirigami.Units.gridUnit * 16,
            root.viewMode === "grid"
                ? root.columns * root.cellWidth + root.inset * 2 + root.scrollGutter
                : root.listNaturalWidth + root.inset * 2 + root.scrollGutter))
    implicitHeight: root.fanMode
        ? Math.max(1, root.fanContentHeight)
        : Math.min(root.maximumHeight, root.chromeHeight
            + Math.max(root.viewMode === "grid" ? root.cellHeight : root.rowHeight, root.contentHeight))
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    function focusFirst(reason: int): void {
        if (!root || !header) return
        if (root.fanMode) {
            fan.requestInitialFocus(reason)
            return
        }
        if (!gridView || !list) return
        const view = root.viewMode === "grid" ? gridView : list
        if (view.currentItem) view.currentItem.forceActiveFocus(reason)
        else header.focusFirst()
    }
    function restoreView(focusReason: int): void {
        if (!controller || !controller.contents || controller.contents.loading) return
        if (root.fanMode) {
            navigationFocusPending = false
            fan.requestInitialFocus(focusReason)
            return
        }
        root.requestCurrentIndexSync()
        const view = root.viewMode === "grid" ? gridView : list
        view.contentY = Math.max(0, Math.min(root.controller.scrollPosition, Math.max(0, view.contentHeight - view.height)))
        const restoreFocus = navigationFocusPending
        navigationFocusPending = false
        Qt.callLater(function() {
            if (!root || !header) return
            if (restoreFocus || !header.activeFocus) root.focusFirst(focusReason)
        })
    }
    // The views write their own current index while they load and scroll, so the
    // container re-applies the selected row instead of binding it once. Writing
    // it inside a model signal would force a synchronous layout while the
    // concatenated proxy is still changing, which crashes the view, so the sync
    // always waits for the event loop.
    function requestCurrentIndexSync(): void {
        Qt.callLater(root.syncCurrentIndex)
    }
    function syncCurrentIndex(): void {
        if (!gridView || !list) return
        const gridIndex = root.gridActionSelected || root.entryCount === 0
            ? root.entryCount : root.controller.selectedIndex
        const listIndex = root.listActionSelected ? root.entryCount
            : root.controller.selectedIndex
        if (gridView.currentIndex !== gridIndex) gridView.currentIndex = gridIndex
        if (list.currentIndex !== listIndex) list.currentIndex = listIndex
    }
    function requestInitialFocus(reason): void {
        if (reason === undefined) reason = Qt.MouseFocusReason
        gridActionSelected = false
        listActionSelected = false
        navigationFocusPending = false
        // Opening does not paint a band: the pointer or the keyboard asks for it.
        Qt.callLater(function() { if (root) root.restoreView(reason) })
    }
    function selectGrid(index: int): void {
        root.pointerEmphasis = false
        // A listing that is still loading has no action row yet, so it cannot
        // take the selection.
        gridActionSelected = !root.controller.contents.loading && index === root.entryCount
        if (!gridActionSelected) controller.select(index)
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    // Shift+arrow keeps the current row as the range anchor and moves the
    // keyboard row without clearing the durable selection.
    function shiftSelectGrid(index: int): void {
        if (!root.controller.selectionActive)
            root.controller.toggleSelected(root.controller.selectedIndex)
        root.controller.extendSelected(index)
        root.controller.focusIndex(index)
        root.pointerEmphasis = false
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    function shiftSelectRow(index: int): void {
        if (!root.controller.selectionActive)
            root.controller.toggleSelected(root.controller.selectedIndex)
        root.controller.extendSelected(index)
        root.controller.focusIndex(index)
        root.pointerEmphasis = false
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    function selectRow(index: int): void {
        root.pointerEmphasis = false
        listActionSelected = !root.controller.contents.loading && index === root.entryCount
        if (!listActionSelected) controller.select(index)
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    function openEntryMenu(anchor: Item, entry: var): bool {
        if (!anchor || !entry || root.fanMode) return false
        root.entryMenuAnchor = anchor
        entryMenu.entryName = String(entry.entryName || "")
        entryMenu.entryUrl = entry.entryUrl
        entryMenu.entryPath = root.controller.localPath(entry.entryUrl)
        entryMenu.directory = entry.directory === true
        entryMenu.open(anchor)
        return true
    }
    function copyEntryPath(): bool {
        const service = root.clipboardService
        if (!service || entryMenu.entryPath.length === 0) return false
        return service.copyText(entryMenu.entryPath)
    }
    onViewModeChanged: {
        root.gridActionSelected = false
        root.listActionSelected = false
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.MouseFocusReason) })
    }
    Connections { target: root.controller; function onRestoreRequested() { root.requestInitialFocus() } }
    Connections {
        target: root.controller
        function onSelectedIndexChanged() { root.requestCurrentIndexSync() }
    }
    Connections {
        target: root.controller.contents
        function onStateChanged() {
            if (!root.controller.contents.loading)
                Qt.callLater(function() { root.restoreView(Qt.MouseFocusReason) })
        }
        function onCountChanged() { root.requestCurrentIndexSync() }
    }
    onGridActionSelectedChanged: root.requestCurrentIndexSync()
    onListActionSelectedChanged: root.requestCurrentIndexSync()
    // Rows of a reparenting flickable never see a secondary click, so the gesture
    // belongs to the container. A handler is used instead of a MouseArea because
    // a MouseArea always publishes its own arrow cursor and would hide the hand
    // of the row under it.
    TapHandler {
        objectName: "folderEntrySecondaryClick"
        enabled: !root.fanMode
        acceptedButtons: Qt.RightButton
        onTapped: function(eventPoint) {
            const view = root.viewMode === "grid" ? gridView : list
            const local = view.mapFromItem(root, eventPoint.position.x, eventPoint.position.y)
            const index = view.indexAt(local.x + view.contentX, local.y + view.contentY)
            if (index >= 0)
                root.openEntryMenu(view.itemAtIndex(index), root.controller.contents.get(index))
        }
    }
    // The fan has no surface of its own: the rows float over the desktop and
    // only their pills and glyphs paint, like the reference stacks. The balloon
    // stays for the flat presentations.
    PunchiBalloonSurface {
        anchors.fill: parent
        visible: !root.fanMode
        objectName: "folderContainerSurface"
        tailEdge: root.tailEdge
        tailHeight: root.tailExtent
        tailBaseScale: 0.9
        tailTipRadius: Math.min(root.tailExtent * 0.22, Kirigami.Units.smallSpacing * 0.65)
        cornerRadius: root.cornerRadius
        fillColor: Qt.alpha(Kirigami.Theme.backgroundColor, root.blurAvailable ? 0.80 : 0.96)
        pointerX: root.pointerX; pointerY: root.pointerY
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.fanMode ? 0 : root.inset
        spacing: Kirigami.Units.largeSpacing
        PunchiPopupHeader {
            id: header
            Layout.fillWidth: true
            // The arc has no card to carry a title or a close control: it is
            // dismissed by clicking outside, with Escape or by its own rows.
            visible: !root.fanMode
            title: root.controller.title
            canGoBack: root.controller.canGoBack
            textShadow: root.textShadow
            onBackRequested: root.controller.back()
            onCloseRequested: root.closeRequested()
        }
        // Raw KIO diagnostic from the last failed file action. It carries the
        // operation message itself; no additional wording is invented here.
        Label {
            id: actionErrorLabel
            objectName: "folderActionError"
            Layout.fillWidth: true
            visible: root.actionError.length > 0
            text: root.actionError
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.negativeTextColor
        }
        Item {
            id: rows
            objectName: "folderEntriesViewport"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            // The layout must reserve room for the presentation, otherwise the
            // popup collapses to its header and no entry can be seen.
            Layout.preferredHeight: root.fanMode
                ? Math.max(1, root.fanContentHeight)
                : Math.max(root.viewMode === "grid" ? root.cellHeight : root.rowHeight, root.contentHeight)
            // The listing keeps the wheel pace it had while a pointer catcher
            // covered it, but a handler leaves the rows' hand cursor alone.
            WheelHandler {
                objectName: "folderListingWheel"
                enabled: !root.fanMode
                acceptedDevices: PointerDevice.Mouse
                onWheel: function(event) {
                    const view = root.viewMode === "grid" ? gridView : list
                    if (view.contentHeight > view.height)
                        view.flick(0, event.angleDelta.y * 2)
                }
            }

            Label {
                anchors.centerIn: parent
                visible: root.controller.contents.loading || root.controller.contents.error.length > 0
                    || (root.controller.contents.count === 0 && root.viewMode !== "grid"
                        && !root.fanMode)
                text: root.controller.contents.error || (root.controller.contents.loading ? qsTr("Loading") : qsTr("Empty"))
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }
            GridView {
                id: gridView
                objectName: "folderGrid"
                anchors.fill: parent
                visible: root.viewMode === "grid" && !root.controller.contents.loading && root.controller.contents.error.length === 0
                clip: true; boundsBehavior: Flickable.StopAtBounds
                cellWidth: (width - root.scrollGutter) / root.columns
                cellHeight: root.cellHeight
                model: entries

                onContentYChanged: if (moving) root.controller.scrollPosition = contentY
                ScrollBar.vertical: PunchiPopupScrollBar {
                    motionEnabled: root.motionEnabled
                    thickness: root.metrics.indicatorThickness
                }
                delegate: PunchiEntryButton {
                    id: gridEntry
                    required property int index
                    required entryName
                    required entryIcon
                    required description
                    required locationAction
                    required directory
                    objectName: locationAction
                        ? "folderOpenLocation" : "folderGridEntry-" + index
                    width: gridView.cellWidth; height: gridView.cellHeight
                    grid: true
                    textShadow: root.textShadow
                    metrics: root.metrics
                    motionEnabled: root.motionEnabled
                    highlighted: GridView.isCurrentItem
                    pointerEmphasis: root.pointerEmphasis
                    selectedEntry: root.controller.isSelectedIndex(gridEntry["index"])
                    selectionActive: root.controller.selectionActive
                    browsable: gridEntry.directory && root.browseSubfolders
                    onHoveredChanged: if (gridEntry.hovered) root.pointerEmphasis = true
                    onClicked: {
                        if (gridEntry.locationAction) { root.controller.openLocation(); return }
                        if (root.controlHeld) {
                            root.pointerEmphasis = false
                            root.controller.toggleSelected(gridEntry.index)
                            return
                        }
                        if (root.shiftHeld) {
                            root.controller.extendSelected(gridEntry.index)
                            return
                        }
                        root.controller.select(gridEntry.index)
                        root.controller.activate(gridEntry.index)
                    }
                    onContextRequested: function(anchor) {
                        root.openEntryMenu(anchor, root.controller.contents.get(gridEntry.index))
                    }
                    Keys.onLeftPressed: function(event) {
                        const target = Math.max(0, gridEntry.index - 1)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectGrid(target)
                        else root.selectGrid(target)
                        event.accepted = true
                    }
                    Keys.onRightPressed: function(event) {
                        const target = Math.min(gridView.count - 1, gridEntry.index + 1)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectGrid(target)
                        else root.selectGrid(target)
                        event.accepted = true
                    }
                    Keys.onUpPressed: function(event) {
                        const target = Math.max(0, gridEntry.index - root.columns)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectGrid(target)
                        else root.selectGrid(target)
                        event.accepted = true
                    }
                    Keys.onDownPressed: function(event) {
                        const target = Math.min(gridView.count - 1, gridEntry.index + root.columns)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectGrid(target)
                        else root.selectGrid(target)
                        event.accepted = true
                    }
                    Keys.onSpacePressed: function(event) {
                        if ((event.modifiers & Qt.ControlModifier) !== 0) {
                            root.pointerEmphasis = false
                            root.controller.toggleSelected(gridEntry.index)
                            event.accepted = true
                        }
                    }
                }
                onCurrentIndexChanged: {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                    if (activeFocus) Qt.callLater(function() {
                        if (root) root.focusFirst(Qt.OtherFocusReason)
                    })
                }
            }
            ListView {
                id: list
                objectName: "folderList"
                anchors.fill: parent
                visible: (root.viewMode === "list" || root.viewMode === "detail")
                    && !root.controller.contents.loading
                    && root.controller.contents.error.length === 0
                clip: true; boundsBehavior: Flickable.StopAtBounds
                model: entries

                onContentYChanged: if (moving) root.controller.scrollPosition = contentY
                ScrollBar.vertical: PunchiPopupScrollBar {
                    motionEnabled: root.motionEnabled
                    thickness: root.metrics.indicatorThickness
                }
                delegate: PunchiEntryButton {
                    id: listEntry
                    required property int index
                    required entryName
                    required entryIcon
                    required description
                    required locationAction
                    required directory
                    objectName: locationAction
                        ? "folderOpenLocation" : "folderListEntry-" + index
                    width: list.width - root.scrollGutter
                    height: root.rowHeight
                    grid: false
                    textShadow: root.textShadow
                    detailed: root.viewMode === "detail"
                    metrics: root.metrics
                    motionEnabled: root.motionEnabled
                    highlighted: ListView.isCurrentItem
                    pointerEmphasis: root.pointerEmphasis
                    selectedEntry: root.controller.isSelectedIndex(listEntry["index"])
                    selectionActive: root.controller.selectionActive
                    browsable: listEntry.directory && root.browseSubfolders
                    onHoveredChanged: if (listEntry.hovered) root.pointerEmphasis = true
                    onClicked: {
                        if (listEntry.locationAction) { root.controller.openLocation(); return }
                        if (root.controlHeld) {
                            root.pointerEmphasis = false
                            root.controller.toggleSelected(listEntry.index)
                            return
                        }
                        if (root.shiftHeld) {
                            root.controller.extendSelected(listEntry.index)
                            return
                        }
                        root.listActionSelected = false
                        root.controller.select(listEntry.index)
                        root.controller.activate(listEntry.index)
                    }
                    onContextRequested: function(anchor) {
                        root.openEntryMenu(anchor, root.controller.contents.get(listEntry.index))
                    }
                    Keys.onUpPressed: function(event) {
                        const target = Math.max(0, listEntry.index - 1)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectRow(target)
                        else root.selectRow(target)
                        event.accepted = true
                    }
                    Keys.onDownPressed: function(event) {
                        const target = Math.min(list.count - 1, listEntry.index + 1)
                        if (event.modifiers & Qt.ShiftModifier) root.shiftSelectRow(target)
                        else root.selectRow(target)
                        event.accepted = true
                    }
                    Keys.onSpacePressed: function(event) {
                        if ((event.modifiers & Qt.ControlModifier) !== 0) {
                            root.pointerEmphasis = false
                            root.controller.toggleSelected(listEntry.index)
                            event.accepted = true
                        }
                    }
                }
                onCurrentIndexChanged: {
                    positionViewAtIndex(currentIndex, ListView.Contain)
                    if (activeFocus) Qt.callLater(function() {
                        if (root) root.focusFirst(Qt.OtherFocusReason)
                    })
                }
            }
            PunchiFanView {
                id: fan
                objectName: "folderFanView"
                anchors.fill: parent
                visible: root.fanMode && !root.controller.contents.loading
                    && root.controller.contents.error.length === 0
                contents: root.controller.contents
                dockEdge: root.dockEdge
                iconSize: Math.round(root.metrics.fanIconSize)
                rowLimit: 6
                maximumContentHeight: root.fanMaximumContentHeight
                showLabels: true
                fontFamily: Kirigami.Theme.defaultFont.family
                fontSize: Kirigami.Theme.defaultFont.pointSize
                motionEnabled: root.motionEnabled
                opened: root.surfaceVisible
                onActivateRequested: function(index) {
                    root.controller.select(index)
                    root.controller.openEntry(index)
                }
                onOpenLocationRequested: root.controller.openLocation()
                onCloseRequested: root.closeRequested()
            }
        }
    }
    PunchiFolderEntryContextMenu {
        id: entryMenu
        motionEnabled: root.motionEnabled
        copyAvailable: root.copyAvailable
        actionsAvailable: root.folderActionsAvailable
        dolphinAvailable: root.dolphinActionsAvailable
        selectionCount: root.controller.selectionCount
        canPaste: root.folderActions !== null && root.folderActions.canPaste === true
        onOpenLocationRequested: {
            // A directory opens where it lives; a file reveals the folder that
            // holds it, which is what the label promises.
            if (entryMenu.directory && entryMenu.entryUrl.toString().length > 0)
                root.controller.open(entryMenu.entryUrl)
            else root.controller.openLocation()
        }
        onCopyPathRequested: root.copyEntryPath()
        onNewWindowRequested: if (root.folderActionsAvailable)
            root.folderActions.openInNewDolphinWindow(root.folderLocation)
        onRevealRequested: if (root.folderActionsAvailable)
            root.folderActions.revealInDolphin(entryMenu.entryUrl)
        onNewFolderRequested: root.openNameDialog("create", "", root.folderLocation)
        onRenameRequested: root.openNameDialog("rename", entryMenu.entryName,
            entryMenu.entryUrl)
        onSelectionMenuRequested: {
            const anchor = root.entryMenuAnchor
            Qt.callLater(function() {
                if (anchor && anchor.visible) selectionMenu.open(anchor)
            })
        }
        onPasteRequested: {
            const destination = entryMenu.directory && entryMenu.entryUrl.toString().length > 0
                ? entryMenu.entryUrl : root.folderLocation
            root.folderActions.paste(destination)
        }
        onPropertiesRequested: if (root.folderActionsAvailable)
            root.folderActions.showProperties(entryMenu.entryUrl)
    }
    property Item entryMenuAnchor: null
    function openNameDialog(mode: string, initialName: string, itemUrl: url): void {
        namePrompt.openFor(mode, initialName, itemUrl,
            mode === "create" ? root.folderLocation : itemUrl)
    }
    // The prompt is a plain layer inside the container popup: a nested
    // Controls dialog would open its own popup stack inside the dock's.
    Item {
        id: namePrompt
        objectName: "folderNameDialog"
        property string mode: "create"
        property string initialName: ""
        property url itemUrl: ""
        property url targetLocation: ""
        readonly property string titleText: namePrompt.mode === "rename"
            ? qsTr("Rename") : namePrompt.mode === "selection"
                ? qsTr("New Folder with Selection") : qsTr("New Folder")
        readonly property string acceptText: namePrompt.mode === "rename"
            ? qsTr("Rename") : qsTr("Create")
        readonly property string normalizedName: nameField.text.trim()
        readonly property bool nameValid: normalizedName.length > 0
            && normalizedName !== "." && normalizedName !== ".."
            && normalizedName.indexOf("/") < 0
        anchors.fill: parent
        visible: false
        z: 100
        // The row click that opens the prompt is still being released in the
        // same input turn; arm the controls on the next turn so that release
        // cannot press Create or dismiss the backdrop it just opened.
        property bool controlsArmed: false
        // The row click that opens the prompt is still being released in the
        // same input turn; wait one short turn before showing the layer so that
        // release cannot press Create or dismiss the backdrop it just opened.
        Timer {
            id: promptShowTimer
            interval: 50
            onTriggered: {
                namePrompt.visible = true
                namePrompt.controlsArmed = true
                nameField.forceActiveFocus()
                nameField.selectAll()
            }
        }
        function openFor(mode: string, initialName: string, itemUrl: url,
                targetLocation: url): void {
            namePrompt.mode = mode
            namePrompt.initialName = initialName
            namePrompt.itemUrl = itemUrl
            namePrompt.targetLocation = targetLocation
            nameField.text = initialName
            namePrompt.controlsArmed = false
            promptShowTimer.restart()
        }
        function close(): void { namePrompt.visible = false }
        function acceptName(): void {
            if (!nameValid || !root.folderActionsAvailable) {
                namePrompt.close()
                return
            }
            if (namePrompt.mode === "rename")
                root.folderActions.rename(namePrompt.itemUrl, normalizedName)
            else if (namePrompt.mode === "selection")
                root.folderActions.newFolderWithSelection(namePrompt.targetLocation,
                    normalizedName, root.controller.selectedUrls)
            else
                root.folderActions.newFolder(namePrompt.targetLocation, normalizedName)
            namePrompt.close()
        }
        // The prompt overlay is the only visible layer: it must take focus for
        // Escape and the field, so the container rows are not reached.
        Keys.onEscapePressed: namePrompt.close()
        onVisibleChanged: {
            // The click that opened the prompt is still being released when the
            // backdrop becomes visible; enable it on the next turn so that same
            // click cannot dismiss the prompt it just opened.
            namePrompt.controlsArmed = false
            promptBackdrop.enabled = false
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.55)
            MouseArea {
                id: promptBackdrop
                anchors.fill: parent
                enabled: namePrompt.controlsArmed
                onClicked: namePrompt.close()
            }
        }
        Rectangle {
            id: promptCard
            width: Math.min(parent.width - Kirigami.Units.largeSpacing * 2,
                Kirigami.Units.gridUnit * 22)
            height: promptColumn.implicitHeight + Kirigami.Units.largeSpacing * 2
            anchors.centerIn: parent
            radius: root.metrics.rowRadius
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
            ColumnLayout {
                id: promptColumn
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing
                Label {
                    Layout.fillWidth: true
                    text: namePrompt.titleText
                    font.bold: true
                }
                TextField {
                    id: nameField
                    objectName: "folderNameField"
                    Layout.fillWidth: true
                    selectByMouse: true
                    onAccepted: if (namePrompt.controlsArmed) namePrompt.acceptName()
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Item { Layout.fillWidth: true }
                    Button {
                        objectName: "folderNameAccept"
                        text: namePrompt.acceptText
                        enabled: namePrompt.controlsArmed && namePrompt.nameValid
                            && root.folderActionsAvailable
                        onClicked: namePrompt.acceptName()
                    }
                    Button {
                        objectName: "folderNameCancel"
                        text: qsTr("Cancel")
                        onClicked: namePrompt.close()
                    }
                }
            }
        }
    }
    PunchiFolderSelectionMenu {
        id: selectionMenu
        motionEnabled: root.motionEnabled
        actionsAvailable: root.folderActionsAvailable
        arkAvailable: root.arkActionAvailable
        selectionCount: root.controller.selectionCount
        canPaste: root.folderActions !== null && root.folderActions.canPaste === true
        clipboardCount: root.folderActions !== null ? root.folderActions.clipboardCount : 0
        onCopyRequested: if (root.folderActionsAvailable)
            root.folderActions.copy(root.controller.selectedUrls)
        onCutRequested: if (root.folderActionsAvailable)
            root.folderActions.cut(root.controller.selectedUrls)
        onPasteRequested: if (root.folderActionsAvailable) {
            const destination = entryMenu.directory && entryMenu.entryUrl.toString().length > 0
                ? entryMenu.entryUrl : root.folderLocation
            root.folderActions.paste(destination)
        }
        onDuplicateRequested: if (root.folderActionsAvailable)
            root.folderActions.duplicate(root.controller.selectedUrls)
        onLinkRequested: if (root.folderActionsAvailable)
            root.folderActions.createLink(root.controller.selectedUrls)
        onCompressRequested: if (root.folderActionsAvailable)
            root.folderActions.compress(root.controller.selectedUrls)
        onNewFolderWithSelectionRequested: root.openNameDialog("selection", "",
            root.folderLocation)
        onTrashRequested: root.openTrashPrompt()
        onClearSelectionRequested: root.controller.clearSelection()
    }
    function openTrashPrompt(): void {
        trashPrompt.count = root.controller.selectionCount
        trashPrompt.controlsArmed = false
        trashPrompt.visible = false
        trashPromptShowTimer.restart()
    }
    Timer {
        id: trashPromptShowTimer
        interval: 50
        onTriggered: {
            trashPrompt.visible = true
            trashPrompt.controlsArmed = true
            trashAccept.forceActiveFocus()
        }
    }
    // Approved destructive-action confirmation. Only these exact strings may
    // change; the owner approved them before implementation.
    Item {
        id: trashPrompt
        objectName: "folderTrashPrompt"
        property int count: 0
        property bool controlsArmed: false
        anchors.fill: parent
        visible: false
        z: 100
        Keys.onEscapePressed: trashPrompt.visible = false
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.55)
            MouseArea {
                anchors.fill: parent
                enabled: trashPrompt.controlsArmed
                onClicked: trashPrompt.visible = false
            }
        }
        Rectangle {
            width: Math.min(parent.width - Kirigami.Units.largeSpacing * 2,
                Kirigami.Units.gridUnit * 24)
            height: trashColumn.implicitHeight + Kirigami.Units.largeSpacing * 2
            anchors.centerIn: parent
            radius: root.metrics.rowRadius
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
            ColumnLayout {
                id: trashColumn
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing
                Label {
                    objectName: "folderTrashTitle"
                    Layout.fillWidth: true
                    text: qsTr("Move to Trash?")
                    font.bold: true
                }
                Label {
                    objectName: "folderTrashBody"
                    Layout.fillWidth: true
                    text: qsTr("Move %1 selected items to the Trash? You can restore them from the Trash.")
                        .arg(trashPrompt.count)
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Button {
                        id: trashAccept
                        objectName: "folderTrashAccept"
                        enabled: trashPrompt.controlsArmed
                        text: qsTr("Move to Trash")
                        onClicked: {
                            root.folderActions.moveToTrash(root.controller.selectedUrls)
                            trashPrompt.visible = false
                        }
                    }
                    Button {
                        objectName: "folderTrashCancel"
                        text: qsTr("Cancel")
                        onClicked: trashPrompt.visible = false
                    }
                }
            }
        }
    }
}
