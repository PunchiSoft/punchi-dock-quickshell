// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Punchi.Kde as Native
import "../../components"
import "../../config"
import "../../adapters/kde"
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
    property alias fanRowLimit: fan.rowLimit
    property alias fanRowAngle: fan.rowArcStepDegrees
    property alias fanSpeedPercent: fan.speedPercent
    property string tailEdge: "bottom"
    property string dockEdge: "bottom"
    // Whether the popup that hosts this content is on screen, so the fan can
    // unfold only when it is going to be seen.
    property bool surfaceVisible: true
    // The popup is playing its exit: the fan folds while the surface still shows.
    property bool surfaceClosing: false
    // Rendered size of the dock icon centred on the pointer position.
    property real originIconSize: 0
    readonly property int fanFoldDuration: fan.foldDuration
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
    Native.FileDragSource { id: fileDrag }
    // The popup closes so it does not cover the place the file is taken to.
    function startEntryDrag(index: int): void {
        const entry = root.controller.contents.get(index)
        if (root.listingBlocked || !entry || !entry.entryUrl) return
        fileDrag.start(entry.entryUrl, entry.entryIcon || "")
        root.closeRequested()
    }
    FontMetrics { id: nameMetrics; font: Kirigami.Theme.defaultFont }
    // The popup never imports Quickshell itself: the dock injects the clipboard
    // service, and an absent one leaves Copy Path disabled.
    readonly property bool copyAvailable: root.clipboardService !== null
    readonly property bool contentsReady: root.controller.contents.ready !== undefined
        ? root.controller.contents.ready === true : !root.controller.contents.loading
    readonly property bool waitingForListing: root.controller.contents.loading && !root.contentsReady
    readonly property bool listingBlocked: root.waitingForListing || root.controller.contents.error.length > 0
    property bool wasWaitingForListing: false
    Component.onCompleted: root.wasWaitingForListing = root.waitingForListing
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
        // Only List and Detail use listNaturalWidth; skipping Grid and Fan
        // avoids calling contents.get() (icon/MIME maps) for every row.
        if (root.viewMode !== "list" && root.viewMode !== "detail") return 0
        const revision = root.controller.contents.revision
        if (revision < 0) return 0
        let widest = 0
        let navigable = false
        for (let index = 0; index < root.entryCount; ++index) {
            const entry = root.controller.contents.get(index)
            widest = Math.max(widest, nameMetrics.advanceWidth(String(entry.entryName || "")))
            if (entry.directory && !entry.locationAction) navigable = true
            if (widest >= root.metrics.maximumRestingNameWidth
                    && (navigable || !root.browseSubfolders))
                break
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
    readonly property real fanBusyFloor: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
    readonly property real fanContentHeight: Math.max(
        root.waitingForListing ? root.fanBusyFloor : 0,
        Math.min(root.fanMaximumContentHeight, fan.implicitHeight))
    implicitWidth: root.fanMode
        ? Math.min(root.maximumWidth, Math.max(root.waitingForListing ? root.fanBusyFloor : 0, fan.implicitWidth))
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
        if (!controller || !controller.contents || root.waitingForListing) return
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
    // A hidden view keeps its model but no area, so it builds no rows; the one
    // that appears takes the area and builds its visible rows at once.
    function fitView(view: Item): void {
        if (!view.visible) {
            view.width = 0
            view.height = 0
            return
        }
        view.width = Qt.binding(function() { return view.parent ? view.parent.width : 0 })
        view.height = Qt.binding(function() { return view.parent ? view.parent.height : 0 })
        view.forceLayout()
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
        // While the listing loads, the grid holds only the location cell. If it
        // stayed current, the rows inserted before it would carry the current
        // index to the last row and make the grid build every row on its way.
        const gridIndex = root.gridActionSelected ? root.entryCount
            : root.entryCount === 0 ? (root.waitingForListing ? -1 : root.entryCount)
            : root.controller.selectedIndex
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
        // A listing that is still waiting for its initial content has no action
        // row yet, so it cannot take the selection.
        gridActionSelected = !root.waitingForListing && index === root.entryCount
        if (!gridActionSelected) controller.select(index)
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    function selectRow(index: int): void {
        root.pointerEmphasis = false
        listActionSelected = !root.waitingForListing && index === root.entryCount
        if (!listActionSelected) controller.select(index)
        root.requestCurrentIndexSync()
        Qt.callLater(function() { root.focusFirst(Qt.TabFocusReason) })
    }
    function openEntryMenu(anchor: Item, entry: var): bool {
        if (!anchor || !entry || root.fanMode || root.listingBlocked) return false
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
            const nowWaiting = root.waitingForListing
            if (root.wasWaitingForListing && !nowWaiting && root.controller.contents.error.length === 0)
                Qt.callLater(function() { root.restoreView(Qt.MouseFocusReason) })
            root.wasWaitingForListing = nowWaiting
        }
        function onCountChanged() { root.requestCurrentIndexSync() }
    }
    onGridActionSelectedChanged: root.requestCurrentIndexSync()
    onWaitingForListingChanged: root.requestCurrentIndexSync()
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
            decorationImagePath: decorationButtons.pathFor("close")
            decorationButtonSize: decorationButtons.buttonSize
            onBackRequested: root.controller.back()
            onCloseRequested: root.closeRequested()
        }
        PunchiDecorationButtonProvider { id: decorationButtons }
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
                objectName: "folderEntriesMessage"
                anchors.centerIn: parent
                visible: !root.waitingForListing && (root.controller.contents.error.length > 0
                    || (root.controller.contents.count === 0 && root.viewMode !== "grid"
                        && !root.fanMode))
                text: root.controller.contents.error || qsTr("Empty")
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }
            PunchiBusyIndicator {
                id: folderBusy
                objectName: "folderEntriesBusy"
                anchors.fill: parent
                waiting: root.waitingForListing
                hostActive: root.surfaceVisible
                reducedMotion: root.reducedMotion
                highContrastBackplate: root.fanMode
                statusText: qsTr("Loading folder contents")
            }
            GridView {
                id: gridView
                objectName: "folderGrid"
                onVisibleChanged: root.fitView(this)
                Component.onCompleted: root.fitView(this)
                visible: root.viewMode === "grid" && !root.listingBlocked
                clip: true; boundsBehavior: Flickable.StopAtBounds
                cellWidth: (width - root.scrollGutter) / root.columns
                cellHeight: root.cellHeight
                model: root.surfaceVisible && root.viewMode === "grid" ? entries : null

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
                    browsable: gridEntry.directory && root.browseSubfolders
                    onHoveredChanged: if (gridEntry.hovered) root.pointerEmphasis = true
                    onClicked: {
                        if (root.listingBlocked) return
                        if (gridEntry.locationAction) root.controller.openLocation()
                        else { root.controller.select(gridEntry.index); root.controller.activate(gridEntry.index) }
                    }
                    onContextRequested: function(anchor) {
                        root.openEntryMenu(anchor, root.controller.contents.get(gridEntry.index))
                    }
                    PunchiEntryDragHandler {
                        enabled: !gridEntry.locationAction
                        onDragStarted: root.startEntryDrag(gridEntry.index)
                    }
                    Keys.onLeftPressed: root.selectGrid(Math.max(0, gridEntry.index - 1))
                    Keys.onRightPressed: root.selectGrid(Math.min(gridView.count - 1, gridEntry.index + 1))
                    Keys.onUpPressed: root.selectGrid(Math.max(0, gridEntry.index - root.columns))
                    Keys.onDownPressed: root.selectGrid(Math.min(gridView.count - 1, gridEntry.index + root.columns))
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
                onVisibleChanged: root.fitView(this)
                Component.onCompleted: root.fitView(this)
                visible: (root.viewMode === "list" || root.viewMode === "detail")
                    && !root.listingBlocked
                clip: true; boundsBehavior: Flickable.StopAtBounds
                model: root.surfaceVisible
                    && (root.viewMode === "list" || root.viewMode === "detail") ? entries : null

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
                    browsable: listEntry.directory && root.browseSubfolders
                    onHoveredChanged: if (listEntry.hovered) root.pointerEmphasis = true
                    onClicked: {
                        if (root.listingBlocked) return
                        if (listEntry.locationAction) { root.controller.openLocation(); return }
                        root.listActionSelected = false
                        root.controller.select(listEntry.index)
                        root.controller.activate(listEntry.index)
                    }
                    onContextRequested: function(anchor) {
                        root.openEntryMenu(anchor, root.controller.contents.get(listEntry.index))
                    }
                    PunchiEntryDragHandler {
                        enabled: !listEntry.locationAction
                        onDragStarted: root.startEntryDrag(listEntry.index)
                    }
                    Keys.onUpPressed: root.selectRow(Math.max(0, listEntry.index - 1))
                    Keys.onDownPressed: root.selectRow(Math.min(list.count - 1, listEntry.index + 1))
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
                visible: root.fanMode && !root.listingBlocked
                contents: root.controller.contents
                dockEdge: root.dockEdge
                iconSize: Math.round(root.metrics.fanIconSize)
                originIcon: Qt.rect(root.pointerX - root.originIconSize / 2,
                    root.pointerY - root.originIconSize / 2, root.originIconSize, root.originIconSize)
                maximumContentHeight: root.fanMaximumContentHeight
                showLabels: true
                fontFamily: Kirigami.Theme.defaultFont.family
                fontSize: Kirigami.Theme.defaultFont.pointSize
                motionEnabled: root.motionEnabled
                // The arc unfolds once its rows are listed; opening on an empty
                // listing would play the reveal before any row exists.
                opened: root.surfaceVisible && !root.surfaceClosing && !root.listingBlocked
                entryDragEnabled: true
                onDragRequested: function(index) { root.startEntryDrag(index) }
                onActivateRequested: function(index) {
                    if (root.listingBlocked) return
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
        onOpenLocationRequested: {
            // A directory opens where it lives; a file reveals the folder that
            // holds it, which is what the label promises.
            if (entryMenu.directory && entryMenu.entryUrl.toString().length > 0)
                root.controller.open(entryMenu.entryUrl)
            else root.controller.openLocation()
        }
        onCopyPathRequested: root.copyEntryPath()
    }
}
