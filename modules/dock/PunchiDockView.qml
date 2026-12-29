// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config"
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiWindowPreviewGeometry.js" as PreviewGeometry

Control {
    id: root

    required property var entries
    property var applicationState: null
    property var updateState: null
    property string dockEdge: "bottom"
    readonly property bool vertical: dockEdge === "left" || dockEdge === "right"
    property int currentIndex: -1
    property bool keyboardNavigationRequested: false
    property point sceneTranslation: Qt.point(0, 0)
    property real availableLength: 0
    property real scrollOffset: 0
    property bool scrollPositionChangedByUser: false
    readonly property real maximumScroll: vertical ? Math.max(0, naturalHeight - height) : 0
    readonly property real centeredScrollOffset: vertical
        ? Math.max(0, Math.min(maximumScroll, topPadding + itemLength / 2 - height / 2)) : 0
    // Center the icon run itself, excluding unequal decorative reserves.
    readonly property real contentCenterOffset: vertical && maximumScroll === 0
        ? (bottomPadding - topPadding) / 2 : 0
    onMaximumScrollChanged: scrollOffset = scrollPositionChangedByUser
        ? Math.max(0, Math.min(maximumScroll, scrollOffset)) : centeredScrollOffset
    onHeightChanged: {
        if (vertical && !scrollPositionChangedByUser) scrollOffset = centeredScrollOffset
        geometryTimer.restart()
    }
    onWidthChanged: geometryTimer.restart()
    onIconSizeChanged: geometryTimer.restart()
    onItemSizeChanged: geometryTimer.restart()
    onItemSpacingChanged: geometryTimer.restart()
    onScrollOffsetChanged: geometryTimer.restart()
    onScreenNameChanged: geometryTimer.restart()
    onScreenOriginXChanged: geometryTimer.restart()
    onScreenOriginYChanged: geometryTimer.restart()
    onMinimizeGeometryEligibleChanged: geometryTimer.restart()
    onMinimizeGeometryHiddenChanged: geometryTimer.restart()
    onScreenWidthChanged: geometryTimer.restart()
    onScreenHeightChanged: geometryTimer.restart()
    onDockEdgeChanged: {
        scrollPositionChangedByUser = false
        scrollOffset = centeredScrollOffset
        pointerEngaged = false
        Qt.callLater(root.updatePointerInteraction)
        geometryTimer.restart()
    }
    Component.onCompleted: geometryTimer.restart()
    Component.onDestruction: {
        if (root.publishedScreenName.length > 0 && root.applicationState
                && typeof root.applicationState.publishMinimizeGeometry === "function") {
            root.applicationState.publishMinimizeGeometry(root.publishedScreenName, [],
                root.publishedVertical)
            root.publishedScreenName = ""
        }
    }
    clip: vertical && maximumScroll > 0
    WheelHandler {
        enabled: root.vertical && root.maximumScroll > 0 && !root.contextMenuOpen
        target: null
        onWheel: function(event) {
            const delta = event.pixelDelta.y || event.angleDelta.y / 120 * (root.itemSize + root.itemSpacing)
            root.scrollPositionChangedByUser = true
            root.scrollOffset = Math.max(0, Math.min(root.maximumScroll, root.scrollOffset - delta))
            Qt.callLater(root.updatePointerInteraction)
            event.accepted = true
        }
    }
    property bool restoreRemovedFocus: false
    property string keyboardFocusId: ""
    property int keyboardFocusIndex: -1
    Connections {
        target: root.entries
        function onCountChanged() { root.reconcileKeyboardFocus() }
    }
    // The running-applications service reports one desktop id per minimize
    // transition; the row it belongs to receives the reaction, and its
    // neighbours only participate in the ripple mode.
    Connections {
        target: root.applicationState
        ignoreUnknownSignals: true
        function onApplicationMinimized(desktopId) { root.triggerMinimizeReaction(desktopId) }
        function onRevisionChanged() { geometryTimer.restart() }
        function onPreviewGroupWindowsChanged() {
            if (!root.applicationState) return
            root.applyGroupSnapshot(
                String(root.applicationState.previewGroupDesktopId || ""),
                root.applicationState.previewGroupWindows)
        }
    }
    readonly property bool hostActive: root.Window.active
    onHostActiveChanged: if (!hostActive) {
        keyboardFocusId = ""
        keyboardNavigationRequested = false
    }
    onVisibleChanged: {
        if (!visible) {
            keyboardNavigationRequested = false
            root.resetPreview()
        }
        geometryTimer.restart()
    }
    readonly property PunchiDockMetrics metrics: PunchiDockMetrics {}
    property int itemSize: metrics.itemSize
    property int iconSize: metrics.iconSize
    property int itemSpacing: metrics.spacing
    property real surfaceRadius: metrics.surfaceRadius
    property int bottomContentPadding: metrics.bottomContentPadding
    property bool magnificationEnabled: true
    property bool reducedMotion: false
    // In-dock window preview. One preview at a time. The morph starts only
    // after the dwell and a real frame; the fixture properties are the test
    // injection point so geometry can be checked without a capture.
    property string previewGeometry: "both"
    property bool previewShowArrows: true
    property rect previewAvailableFrame: Qt.rect(0, 0, 1920, 1080)
    property string previewFixtureSource: ""
    property real previewFixtureAspect: 16 / 9
    property var previewFixtureWindows: []
    property int previewDwellDuration: metrics.previewDwellDuration
    property int previewCloseGrace: metrics.previewCloseGrace
    property int previewCaptureWidth: 640
    property int previewCaptureHeight: 400
    property var rejectedGroupPreview: null
    property string previewState: "idle"
    property int previewIndex: -1
    property string previewAppId: ""
    property string previewImageSource: ""
    property real previewAspect: 0
    property rect previewStartFrame: Qt.rect(0, 0, 0, 0)
    property rect previewTargetFrame: Qt.rect(0, 0, 0, 0)
    property real previewProgress: 0
    property bool previewHovered: false
    property bool previewTileHovered: false
    property int previewTransitionDuration: Kirigami.Units.veryLongDuration
    property int previewPendingRequest: 0
    property int previewRequest: 0
    property int previewCandidateIndex: -1
    property string previewCandidateAppId: ""
    property string previewCandidateDesktopId: ""
    property rect previewCandidateStartFrame: Qt.rect(0, 0, 0, 0)
    property bool previewCandidateIsGroup: false
    property var previewGroupWindows: []
    property int previewGroupIndex: 0
    property string previewSelectedWinId: ""
    property string previewGroupDesktopId: ""
    property int previewSlideDirection: 0
    property int previewPendingSlideDirection: 0
    readonly property bool previewIsGroup: root.previewGroupWindows.length >= 2
    readonly property var previewCurrentWindow: root.previewIsGroup
        && root.previewGroupIndex >= 0
        && root.previewGroupIndex < root.previewGroupWindows.length
        ? root.previewGroupWindows[root.previewGroupIndex] : null
    readonly property int previewIndicatorReserve: root.previewIsGroup
        ? Math.max(24, Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing) : 0
    readonly property bool previewActive: previewIndex >= 0 && previewState !== "idle"
    signal exactWindowActivated(string desktopId, string winId)
    signal exactWindowCloseRequested(string desktopId, string winId)
    readonly property bool previewOpen: previewIndex >= 0 && previewProgress > 0
    // Expand neighbouring tiles relative to the unmagnified icon footprint so
    // an open preview keeps the dock's default inter-icon spacing on both sides.
    readonly property rect previewLayoutFrame: {
        if (previewIndex < 0 || vertical) return Qt.rect(0, 0, 0, 0)
        const center = leftPadding + previewIndex * (itemSize + itemSpacing) + itemSize / 2
        return Qt.rect(center - iconSize / 2, previewStartFrame.y, iconSize, iconSize)
    }
    readonly property var previewSides: PreviewGeometry.sideExtra(
        previewLayoutFrame, previewTargetFrame, previewProgress)
    readonly property real previewLeftExtra: previewIndex >= 0 ? previewSides.left : 0
    readonly property real previewRightExtra: previewIndex >= 0 ? previewSides.right : 0
    readonly property real previewFinalLeftExtra: previewIndex >= 0
        ? PreviewGeometry.sideExtra(previewLayoutFrame, previewTargetFrame, 1).left : 0
    readonly property real previewHorizontalOffset: (previewRightExtra - previewLeftExtra) / 2
    readonly property real previewLayoutExtra: vertical ? 0 : previewLeftExtra + previewRightExtra
    readonly property real previewIconOpacity: previewIndex >= 0
        ? Math.max(0, 1 - previewProgress / 0.35) : 1
    readonly property rect previewFrame: preview ? preview.frame : Qt.rect(0, 0, 0, 0)
    // The window input region covers the final frame for the whole preview
    // lifetime, so the compositor mask is not rewritten on every animation
    // frame. Hit testing still uses the rendered frame above.
    readonly property rect previewInputFrame: {
        if (previewIndex < 0 || previewTargetFrame.width <= 0)
            return Qt.rect(0, 0, 0, 0)
        const start = previewStartFrame
        const target = previewTargetFrame
        const left = Math.min(start.x, target.x) + previewFinalLeftExtra
        const right = Math.max(start.x + start.width, target.x + target.width)
            + previewFinalLeftExtra
        const top = Math.min(start.y, target.y)
        const bottom = Math.max(start.y + start.height, target.y + target.height)
        return Qt.rect(left, top, right - left, bottom - top)
    }
    readonly property real restingWidth: (vertical ? (itemCount > 0 ? itemSize : 0) : itemLength)
        + leftPadding + rightPadding
    property string windowMinimizeReaction: "none"
    Behavior on previewProgress {
        enabled: !root.reducedMotion && root.previewActive
        NumberAnimation {
            duration: root.previewTransitionDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.previewState === "closing"
                ? PunchiMotion.exit : PunchiMotion.enter
        }
    }
    onPreviewProgressChanged: {
        if (root.previewState === "closing" && root.previewProgress <= 0) {
            const reevaluate = root.pointerHovered
            root.resetPreview()
            if (reevaluate) Qt.callLater(root.updatePreviewFromPointer)
        } else if (root.previewState === "opening" && root.previewProgress >= 1)
            root.previewState = "open"
    }
    onPreviewStateChanged: {
        if (root.previewState === "idle" && root.previewProgress !== 0)
            root.previewProgress = 0
    }
    onPreviewGeometryChanged: {
        root.rejectedGroupPreview = null
        if (root.previewGeometry === "off") root.resetPreview()
        else root.recomputePreviewTarget()
    }
    onPreviewAvailableFrameChanged: {
        root.rejectedGroupPreview = null
        root.recomputePreviewTarget()
    }
    property int minimizeTargetIndex: -1
    property int minimizeRevision: 0
    property string screenName: ""
    property bool minimizeGeometryEligible: true
    property bool minimizeGeometryHidden: false
    property real screenWidth: 0
    property real screenHeight: 0
    property string publishedScreenName: ""
    property bool publishedVertical: false
    property real screenOriginX: 0
    property real screenOriginY: 0
    property real maximumIconScale: 2.0
    property int clickDuration: Kirigami.Units.longDuration
    readonly property real clickTopReserve: Math.ceil(iconSize * 0.45)
    property int waveEnterDuration: 110
    property int waveLeaveDuration: 85
    readonly property real boundedZoomScale: Number.isFinite(maximumIconScale)
        ? Math.max(1, Math.min(3, maximumIconScale)) : 1
    // The normal theme size retains the percentage contract. Smaller bases can
    // reach the same theme-derived ceiling; 100% always means no enlargement.
    readonly property real maximumIconSize: iconSize
        + (Math.max(iconSize, metrics.maximumMagnifiedIconSize) - iconSize) * (boundedZoomScale - 1) / 2
    readonly property real boundedIconScale: Number.isFinite(iconSize) && iconSize > 0
        ? maximumIconSize / iconSize : 1
    readonly property real tooltipReserve: Math.ceil(tooltipFont.height
        + tooltipStyle.padding * 2 + tooltipStyle.tailHeight + tooltipStyle.gap)
    readonly property real waveTopReserve: Math.ceil((itemSize + iconSize) * 0.5 * (boundedIconScale - 1))
        + tooltipReserve + clickTopReserve
    readonly property real waveSideReserve: Math.ceil(wave.maximumShift
        + itemSize * (boundedIconScale - 1) / 2)
    readonly property real waveBottomReserve: Math.ceil(Math.max(0,
        (itemSize - iconSize) * 0.5 * (boundedIconScale - 1)))
    property real lastPointerX: 0
    property bool pointerEngaged: false
    readonly property bool pointerHovered: pointerEngaged
    readonly property int itemCount: tiles.count
    signal itemActivated(string appId)
    signal itemNewWindowRequested(string appId)
    signal itemCloseRequested(string appId)
    signal closeRequested()
    signal settingsRequested()
    property bool contextMenuOpen: false
    property string openContainerId: ""
    signal contextMenuRequested(Item sourceItem, string appId, string title, point position)

    // File drops. The dock provides dropAcceptor(appId, urls) -> bool or a
    // batched dropAcceptanceBatch(appIds, urls) -> ({appId: bool}) so MIME
    // lookups run once per drag instead of once per dock item.
    property var dropAcceptor: null
    property var dropAcceptanceBatch: null
    signal filesDropped(string appId, var urls)
    // Holding a file over a running application raises its window.
    signal dropDwellActivationRequested(string appId)
    readonly property bool fileDragActive: fileDrop.containsDrag
    property string dropAppId: ""
    property var dropAcceptance: ({})
    function acceptsDrop(appId: string): bool { return dropAcceptance[appId] === true }
    function computeDropAcceptance(urls): void {
        const appIds = []
        for (let row = 0; row < root.entries.count; ++row) {
            const id = String(root.entries.get(row).appId || "")
            if (id.length > 0) appIds.push(id)
        }
        if (typeof root.dropAcceptanceBatch === "function") {
            root.dropAcceptance = root.dropAcceptanceBatch(appIds, urls) || ({})
            return
        }
        const result = {}
        for (let i = 0; i < appIds.length; ++i) {
            const id = appIds[i]
            result[id] = typeof root.dropAcceptor === "function"
                && root.dropAcceptor(id, urls) === true
        }
        root.dropAcceptance = result
    }
    function updateFileDrag(drag): void {
        const position = Qt.point(drag.x, drag.y)
        // The magnification wave follows the file as it follows the pointer.
        lastPointerX = vertical ? position.y + scrollOffset : position.x
        pointerEngaged = true
        const tile = root.launcherAt(position)
        const id = tile ? tile.appId : ""
        if (id !== root.dropAppId) {
            root.dropAppId = id
            dropDwell.restart()
        }
        const accepted = id.length > 0 && root.acceptsDrop(id)
        // Always report "copy" to the source: the dock performs the real operation,
        // so no source application deletes its own copy.
        if (accepted) drag.accept(Qt.CopyAction)
        else drag.accepted = false
    }
    function clearFileDrag(): void {
        dropDwell.stop()
        root.dropAppId = ""
        root.dropAcceptance = ({})
        pointerEngaged = pointer.hovered
        root.updatePointerInteraction()
    }
    Timer {
        id: dropDwell
        interval: 700
        onTriggered: {
            const id = root.dropAppId
            if (id.length === 0 || id.startsWith("item:") || !root.applicationState) return
            if (root.applicationState.isRunning(id)) root.dropDwellActivationRequested(id)
        }
    }
    DropArea {
        id: fileDrop
        parent: root
        anchors.fill: parent
        z: 1000
        onEntered: function(drag) {
            if (!drag.hasUrls) { drag.accepted = false; return }
            root.computeDropAcceptance(drag.urls)
            root.updateFileDrag(drag)
            // Qt keeps sending moves and the drop only after an accepted enter:
            // always accept it and let each position decide which item takes the files.
            drag.accept(Qt.CopyAction)
        }
        onPositionChanged: function(drag) { root.updateFileDrag(drag) }
        onExited: root.clearFileDrag()
        onDropped: function(drop) {
            const tile = root.launcherAt(Qt.point(drop.x, drop.y))
            const id = tile ? tile.appId : ""
            if (id.length > 0 && drop.hasUrls && root.acceptsDrop(id)) {
                drop.accept(Qt.CopyAction)
                // On Wayland the dock has no keyboard focus and never sees Ctrl/Shift,
                // so a folder decides by itself: move on one disk, copy across disks.
                root.filesDropped(id, drop.urls)
            }
            root.clearFileDrag()
        }
    }
    readonly property bool keyboardFocused: currentIndex >= 0 && currentIndex < tiles.count
        && tiles.itemAt(currentIndex).activeFocus
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onPressedChanged: if (pressed) root.releaseKeyboardNavigation()
        onTapped: function(eventPoint) {
            const tile = root.launcherAt(eventPoint.position)
            if (tile) root.itemNewWindowRequested(tile.appId)
        }
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onPressedChanged: if (pressed) root.releaseKeyboardNavigation()
        onTapped: function(eventPoint) {
            const tile = root.launcherAt(eventPoint.position)
            root.contextMenuRequested(tile || root, tile ? tile.appId : "",
                tile ? tile.title : "", eventPoint.position)
        }
    }

    readonly property real itemLength: itemCount * itemSize + Math.max(0, itemCount - 1) * itemSpacing
    implicitWidth: root.restingWidth + root.previewLayoutExtra
    readonly property real naturalHeight: (vertical ? itemLength : (itemCount > 0 ? itemSize : 0)) + topPadding + bottomPadding
    implicitHeight: vertical && availableLength > 0 ? Math.min(naturalHeight, availableLength) : naturalHeight
    focusPolicy: Qt.NoFocus
    padding: metrics.padding
    bottomPadding: vertical ? padding + waveSideReserve + bottomContentPadding : bottomContentPadding + waveBottomReserve
    topPadding: padding + (vertical ? waveSideReserve : waveTopReserve)
    leftPadding: padding + (vertical ? (dockEdge === "right" ? waveTopReserve : waveBottomReserve) : waveSideReserve)
    rightPadding: padding + (vertical ? (dockEdge === "left" ? waveTopReserve : waveBottomReserve) : waveSideReserve)

    PunchiTooltipStyle { id: tooltipStyle }
    FontMetrics { id: tooltipFont; font: root.font }
    function updatePointerInteraction(): void {
        const position = pointer.point.position
        const bounds = interactionBounds
        const inside = pointer.hovered && position.x >= bounds.x
            && position.x <= bounds.x + bounds.width && position.y >= bounds.y
            && position.y <= bounds.y + bounds.height
        if (inside) lastPointerX = vertical ? position.y + scrollOffset : position.x
        pointerEngaged = inside
        root.updatePreviewFromPointer()
    }

    HoverHandler {
        id: pointer
        enabled: root.enabled && root.visible
        blocking: false
        onPointChanged: root.updatePointerInteraction()
        onHoveredChanged: root.updatePointerInteraction()
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    PunchiDockMagnification {
        id: wave
        active: (root.pointerHovered || root.contextMenuOpen
            || (root.previewActive && root.previewState !== "closing"))
            && root.visible && root.enabled
        enabled: root.magnificationEnabled
        reducedMotion: root.reducedMotion
        pointerX: {
            if (root.previewIndex >= 0 && !root.vertical) {
                return root.leftPadding
                    + root.previewIndex * (root.itemSize + root.itemSpacing)
                    + root.itemSize / 2
            }
            return root.lastPointerX
        }
        weight: root.previewIndex >= 0 ? Math.max(0, 1 - root.previewProgress) : 1
        itemPitch: root.itemSize + root.itemSpacing
        iconSize: root.iconSize
        // Magnify the natural icon cell, not extra layout padding in a wider slot.
        itemSize: Math.min(root.itemSize, root.iconSize + root.metrics.itemSize - root.metrics.iconSize)
        activeIndex: root.previewActive && root.previewState !== "closing"
            && root.previewIndex >= 0 && root.previewIndex < root.itemCount
            ? root.previewIndex
            : (root.itemCount > 0 ? Math.max(0, Math.min(root.itemCount - 1,
                Math.floor((root.lastPointerX - (root.vertical ? root.topPadding : root.leftPadding) + root.itemSpacing / 2) / wave.itemPitch))) : -1)
        maximumScale: root.boundedIconScale
        enterDuration: root.waveEnterDuration
        leaveDuration: root.waveLeaveDuration
    }

    function previewDesktopId(appId): string {
        if (root.applicationState && typeof root.applicationState.desktopIdFor === "function")
            return root.normalizedDesktopId(root.applicationState.desktopIdFor(appId))
        return ""
    }
    function previewWindowCount(appId): int {
        if (!root.applicationState || typeof root.applicationState.windowCount !== "function")
            return -1
        const count = Number(root.applicationState.windowCount(appId))
        return Number.isFinite(count) ? Math.max(0, Math.min(4096, count)) : -1
    }
    function groupPreviewSupported(): bool {
        if (root.previewFixtureWindows && root.previewFixtureWindows.length >= 2) return true
        return !!(root.applicationState
            && typeof root.applicationState.requestWindowGroup === "function"
            && typeof root.applicationState.requestWindowThumbnail === "function")
    }
    function canPreview(tile): bool {
        if (!tile || root.vertical || !root.enabled || !root.visible || root.previewGeometry === "off") return false
        if (String(tile.appId).startsWith("item:")) return false
        if (!root.applicationState || !root.applicationState.isRunning(tile.appId)) return false
        const count = root.previewWindowCount(tile.appId)
        if (count === 0) return false
        if (count >= 2) return root.groupPreviewSupported()
        return root.previewFixtureSource.length > 0
            || (root.applicationState
                && typeof root.applicationState.requestThumbnail === "function")
    }
    function renderedPreviewFrame(tile): rect {
        if (!tile) return Qt.rect(0, 0, 0, 0)
        const top = tile.iconTopCenter
        const size = tile.iconSize * tile.visualIconScale
        return Qt.rect(top.x - size / 2, top.y, size, size)
    }
    function previewTargetFor(start, aspect, reserveBottom): rect {
        const reserve = reserveBottom !== undefined ? reserveBottom : root.previewIndicatorReserve
        const target = PreviewGeometry.targetRect(start, aspect,
            root.previewAvailableFrame, root.dockEdge, root.previewGeometry,
            {preferredWidth: root.metrics.previewPreferredWidth,
                maximumWidth: root.metrics.previewMaximumWidth,
                minimumWidth: root.metrics.previewMinimumWidth,
                minimumHeight: root.metrics.previewMinimumHeight,
                minimumGroupWidth: Math.max(Kirigami.Units.gridUnit * 8, 128),
                minimumGroupHeight: Math.max(Kirigami.Units.gridUnit * 4, 64)}, reserve)
        return target || Qt.rect(0, 0, 0, 0)
    }
    function recomputePreviewTarget(): void {
        if (root.previewIndex < 0 || root.previewAspect <= 0) return
        const target = root.previewTargetFor(root.previewStartFrame, root.previewAspect)
        if (target.width > 0) root.previewTargetFrame = target
        else root.closePreview(true)
    }
    function updatePreviewFromPointer(): void {
        if (!root.enabled || !root.visible) return
        if (!root.pointerHovered) {
            root.rejectedGroupPreview = null
            root.previewTileHovered = false
            if (root.previewState === "dwell" || root.previewState === "capturing")
                root.cancelPreviewCandidate()
            if (root.previewIndex >= 0 && !root.previewHovered)
                root.schedulePreviewClose()
            return
        }
        const tile = root.launcherAt(pointer.point.position)
        const rejected = root.rejectedGroupPreview
        if (rejected) {
            // Layout updates can replay hover without a new pointer entry.
            if (tile && tile.itemIndex === rejected.index && tile.appId === rejected.appId
                    && tile.iconSize * tile.visualIconScale === rejected.size) return
            root.rejectedGroupPreview = null
        }
        if (!tile) {
            root.previewTileHovered = false
            if (root.previewState === "dwell" || root.previewState === "capturing")
                root.cancelPreviewCandidate()
            if (root.previewIndex >= 0 && !root.previewHovered)
                root.schedulePreviewClose()
            return
        }
        if (root.previewIndex >= 0) {
            if (tile.itemIndex === root.previewIndex) {
                root.previewTileHovered = true
                root.keepPreviewOpen()
            } else {
                root.previewTileHovered = false
                if (root.previewState !== "closing") root.closePreview(false)
            }
            return
        }
        root.previewTileHovered = false
        if (root.previewState === "dwell" || root.previewState === "capturing") {
            if (tile.itemIndex !== root.previewCandidateIndex)
                root.beginPreviewCandidate(tile)
            return
        }
        root.beginPreviewCandidate(tile)
    }
    function beginPreviewCandidate(tile): void {
        if (!tile) return
        if (root.previewState === "dwell" && tile.index === root.previewCandidateIndex) return
        if (root.previewIndex >= 0) root.closePreview(true)
        if (!root.canPreview(tile)) {
            root.cancelPreviewCandidate()
            return
        }
        root.cancelPreviewCandidate()
        root.previewCandidateIndex = tile.index
        root.previewCandidateAppId = tile.appId
        root.previewCandidateDesktopId = root.previewDesktopId(tile.appId)
        root.previewCandidateStartFrame = Qt.rect(0, 0, 0, 0)
        root.previewState = "dwell"
        dwellTimer.restart()
    }
    function cancelPreviewCandidate(): void {
        dwellTimer.stop()
        const wasGroup = root.previewCandidateIsGroup
        if (root.previewPendingRequest > 0) {
            const pending = root.previewPendingRequest
            root.previewPendingRequest = 0
            if (root.previewRequest === pending) root.previewRequest = 0
            if (root.applicationState && typeof root.applicationState.releaseThumbnail === "function")
                root.applicationState.releaseThumbnail(pending)
        }
        if (wasGroup && root.previewIndex < 0 && root.applicationState
                && typeof root.applicationState.clearWindowGroup === "function") {
            root.applicationState.clearWindowGroup()
        }
        root.previewCandidateIndex = -1
        root.previewCandidateAppId = ""
        root.previewCandidateDesktopId = ""
        root.previewCandidateStartFrame = Qt.rect(0, 0, 0, 0)
        root.previewCandidateIsGroup = false
        if (root.previewIndex < 0) root.previewState = "idle"
    }
    function pickInitialGroupIndex(windows): int {
        if (!windows || windows.length === 0) return 0
        let bestIdx = 0
        let bestMs = -1
        for (let i = 0; i < windows.length; ++i) {
            if (windows[i] && windows[i].active === true) return i
            const ms = Number(windows[i] && windows[i].lastActivatedMs || 0)
            if (ms > bestMs) {
                bestMs = ms
                bestIdx = i
            }
        }
        return bestIdx
    }
    function startGroupCapture(desktopId, winId): void {
        if (root.previewPendingRequest > 0) {
            const oldReq = root.previewPendingRequest
            root.previewPendingRequest = 0
            if (root.applicationState && typeof root.applicationState.releaseThumbnail === "function")
                root.applicationState.releaseThumbnail(oldReq)
        }
        if (!winId || winId.length === 0 || !root.applicationState
                || typeof root.applicationState.requestWindowThumbnail !== "function") return
        const req = Number(root.applicationState.requestWindowThumbnail(
            desktopId, winId, root.previewCaptureWidth, root.previewCaptureHeight))
        root.previewPendingRequest = req > 0 ? req : 0
    }
    function applyGroupSnapshot(desktopId, rawWindows): void {
        const list = (rawWindows && typeof rawWindows.length === "number") ? rawWindows : []
        const isCandidate = root.previewCandidateIsGroup
            && root.previewCandidateIndex >= 0
            && desktopId === root.previewCandidateDesktopId
        const isOpenGroup = root.previewIndex >= 0
            && root.previewGroupDesktopId.length > 0
            && desktopId === root.previewGroupDesktopId
        if (!isCandidate && !isOpenGroup) return
        if (list.length === 0) {
            if (isOpenGroup) root.closePreview(true)
            else root.cancelPreviewCandidate()
            return
        }
        if (isCandidate) {
            if (list.length === 1) {
                // Directly capture the sole eligible window by exact handle instead
                // of re-calling startPreviewCapture(), which would re-query global count.
                const sole = list[0]
                const soleWinId = String(sole.winId || "")
                if (soleWinId.length === 0) {
                    root.cancelPreviewCandidate()
                    return
                }
                const soleSource = sole.source ? String(sole.source) : ""
                const soleAspect = Number(sole.aspect || 0) > 0
                    ? Number(sole.aspect) : root.previewFixtureAspect
                root.previewGroupWindows = []
                root.previewGroupDesktopId = desktopId
                root.previewGroupIndex = 0
                root.previewSelectedWinId = soleWinId
                root.previewCandidateIsGroup = false
                if (soleSource.length > 0) {
                    root.openPreviewWithSource(soleSource, soleAspect)
                    return
                }
                root.startGroupCapture(desktopId, soleWinId)
                return
            }
            const initialIdx = root.pickInitialGroupIndex(list)
            const chosen = list[initialIdx]
            root.previewGroupWindows = list
            root.previewGroupDesktopId = desktopId
            root.previewGroupIndex = initialIdx
            root.previewSelectedWinId = String(chosen.winId || "")
            const reserve = Math.max(24, Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing)
            const initialSource = chosen.source ? String(chosen.source) : ""
            const initialAspect = Number(chosen.aspect || 0) > 0
                ? Number(chosen.aspect) : root.previewFixtureAspect
            const target = root.previewTargetFor(root.previewCandidateStartFrame, initialAspect, reserve)
            if (!(target.width > 0)) {
                if (root.pointerHovered) {
                    root.rejectedGroupPreview = {
                        index: root.previewCandidateIndex,
                        appId: root.previewCandidateAppId,
                        size: root.previewCandidateStartFrame.height,
                        count: root.previewWindowCount(root.previewCandidateAppId)
                    }
                }
                root.resetPreview()
                return
            }
            root.previewIndex = root.previewCandidateIndex
            root.previewAppId = root.previewCandidateAppId
            root.previewAspect = initialAspect
            root.previewStartFrame = root.previewCandidateStartFrame
            root.previewTargetFrame = target
            root.previewImageSource = initialSource
            root.previewCandidateIndex = -1
            root.previewCandidateAppId = ""
            root.previewCandidateDesktopId = ""
            root.previewCandidateIsGroup = false
            const currentTile = root.pointerHovered ? root.launcherAt(pointer.point.position) : null
            root.previewTileHovered = !!currentTile && currentTile.itemIndex === root.previewIndex
            root.previewTransitionDuration = Kirigami.Units.veryLongDuration
            root.previewState = "opening"
            if (root.previewProgress >= 1) root.previewState = "open"
            else root.previewProgress = 1
            if (initialSource.length === 0)
                root.startGroupCapture(desktopId, root.previewSelectedWinId)
            return
        }
        // Update an already open carousel preserving selection by exact winId.
        const prevIndex = root.previewGroupIndex
        const prevWinId = root.previewSelectedWinId
        let nextIndex = -1
        for (let i = 0; i < list.length; ++i) {
            if (String(list[i].winId || "") === prevWinId) {
                nextIndex = i
                break
            }
        }
        if (nextIndex < 0) {
            nextIndex = Math.min(prevIndex, list.length - 1)
            root.previewImageSource = ""
            root.previewSelectedWinId = String(list[nextIndex].winId || "")
            if (list.length >= 2)
                root.startGroupCapture(desktopId, root.previewSelectedWinId)
        }
        root.previewGroupWindows = list
        root.previewGroupIndex = nextIndex
        if (list.length === 1) {
            // Seamlessly drop carousel chrome when only one window remains while
            // keeping the desktopId tracked so a subsequent 1 -> 0 closes cleanly,
            // and fetch the sole surviving frame if the removed window left it blank.
            const soleWinId = String(list[0].winId || "")
            const soleSource = list[0].source ? String(list[0].source) : ""
            root.previewGroupWindows = []
            root.previewGroupIndex = 0
            root.previewSelectedWinId = soleWinId
            if (root.previewImageSource.length === 0 && soleWinId.length > 0) {
                if (soleSource.length > 0) root.previewImageSource = soleSource
                else root.startGroupCapture(desktopId, soleWinId)
            }
            root.recomputePreviewTarget()
        }
    }
    function selectGroupIndex(targetIndex, direction): void {
        if (!root.previewIsGroup) return
        const count = root.previewGroupWindows.length
        const nextIdx = ((targetIndex % count) + count) % count
        if (nextIdx === root.previewGroupIndex) return
        const prevSource = root.previewImageSource
        const nextWin = root.previewGroupWindows[nextIdx]
        const slideDir = direction !== undefined ? direction : (nextIdx > root.previewGroupIndex ? 1 : -1)
        root.previewSlideDirection = slideDir
        root.previewGroupIndex = nextIdx
        root.previewSelectedWinId = String(nextWin.winId || "")
        const nextFixtureSource = nextWin.source ? String(nextWin.source) : ""
        if (nextFixtureSource.length > 0) {
            root.previewPendingSlideDirection = 0
            root.previewImageSource = nextFixtureSource
            if (preview) preview.triggerSlide(prevSource, slideDir)
            return
        }
        // Keep the current capture on screen until the new frame arrives so
        // the carousel slides between two real windows with no blank flash.
        root.previewPendingSlideDirection = slideDir
        root.startGroupCapture(root.previewGroupDesktopId, root.previewSelectedWinId)
    }
    function startPreviewCapture(): void {
        root.rejectedGroupPreview = null
        if (root.previewCandidateIndex < 0
                || !root.applicationState
                || !root.applicationState.isRunning(root.previewCandidateAppId)) {
            root.cancelPreviewCandidate()
            return
        }
        // Freeze the icon geometry when the morph is ready to start, not when
        // the dwell began: the magnification wave may still be settling.
        const candidateTile = tiles.itemAt(root.previewCandidateIndex)
        if (!candidateTile) { root.cancelPreviewCandidate(); return }
        root.previewCandidateStartFrame = root.renderedPreviewFrame(candidateTile)
        const count = root.previewWindowCount(root.previewCandidateAppId)
        if (count >= 2) {
            if (!root.groupPreviewSupported()) {
                root.cancelPreviewCandidate()
                return
            }
            root.previewCandidateIsGroup = true
            root.previewState = "capturing"
            if (root.previewFixtureWindows && root.previewFixtureWindows.length >= 2) {
                root.applyGroupSnapshot(root.previewCandidateDesktopId, root.previewFixtureWindows)
                return
            }
            if (!root.applicationState.requestWindowGroup(root.previewCandidateDesktopId)) {
                root.cancelPreviewCandidate()
            }
            return
        }
        if (root.previewFixtureSource.length > 0) {
            root.openPreviewWithSource(root.previewFixtureSource, root.previewFixtureAspect)
            return
        }
        if (typeof root.applicationState.requestThumbnail !== "function") {
            root.cancelPreviewCandidate()
            return
        }
        root.previewState = "capturing"
        root.previewRequest = Number(root.applicationState.requestThumbnail(
            root.previewCandidateDesktopId,
            root.previewCaptureWidth, root.previewCaptureHeight))
        root.previewPendingRequest = root.previewRequest
        if (!(root.previewPendingRequest > 0)) root.resetPreview()
    }
    function acceptThumbnail(requestId, desktopId, status, source, width, height): void {
        // Shared applicationState broadcasts thumbnailReady to every dock on
        // every monitor. Never release a token this dock is not waiting for:
        // another monitor's dock owns it, or cancelPreviewCandidate() already
        // released our cancelled request.
        if (Number(requestId) !== root.previewPendingRequest) return
        if (root.previewIsGroup) {
            root.previewPendingRequest = 0
            const pendingDir = root.previewPendingSlideDirection
            root.previewPendingSlideDirection = 0
            if (String(desktopId) !== root.previewGroupDesktopId
                    || String(status) !== "ok" || String(source).length === 0
                    || !(Number(width) > 0) || !(Number(height) > 0)) {
                root.previewImageSource = ""
                return
            }
            const prevSource = root.previewImageSource
            if (root.previewRequest > 0 && root.previewRequest !== Number(requestId)
                    && root.applicationState && typeof root.applicationState.releaseThumbnail === "function")
                root.applicationState.releaseThumbnail(root.previewRequest)
            root.previewRequest = Number(requestId)
            root.previewAspect = Number(width) / Number(height)
            root.previewImageSource = String(source)
            if (pendingDir !== 0 && prevSource.length > 0 && preview)
                preview.triggerSlide(prevSource, pendingDir)
            return
        }
        // Sole-eligible window resolved from a multi-window group snapshot.
        if (root.previewIndex >= 0 && root.previewGroupDesktopId.length > 0
                && root.previewSelectedWinId.length > 0
                && String(desktopId) === root.previewGroupDesktopId) {
            root.previewPendingRequest = 0
            if (String(status) !== "ok" || String(source).length === 0
                    || !(Number(width) > 0) || !(Number(height) > 0)) {
                root.closePreview(true)
                return
            }
            if (root.previewRequest > 0 && root.previewRequest !== Number(requestId)
                    && root.applicationState && typeof root.applicationState.releaseThumbnail === "function")
                root.applicationState.releaseThumbnail(root.previewRequest)
            root.previewRequest = Number(requestId)
            root.previewAspect = Number(width) / Number(height)
            root.previewImageSource = String(source)
            root.recomputePreviewTarget()
            return
        }
        if (root.previewState !== "capturing")
            return
        root.previewPendingRequest = 0
        if (String(desktopId) !== root.previewCandidateDesktopId
                || !root.applicationState.isRunning(root.previewCandidateAppId)
                || String(status) !== "ok" || String(source).length === 0
                || !(Number(width) > 0) || !(Number(height) > 0)) {
            root.resetPreview()
            return
        }
        root.previewRequest = Number(requestId)
        root.openPreviewWithSource(String(source), Number(width) / Number(height))
    }
    function openPreviewWithSource(source, aspect): void {
        if (root.previewCandidateIndex < 0 || !(aspect > 0)) {
            root.resetPreview()
            return
        }
        const target = root.previewTargetFor(root.previewCandidateStartFrame, aspect)
        if (!(target.width > 0)) {
            root.resetPreview()
            return
        }
        root.previewIndex = root.previewCandidateIndex
        root.previewAppId = root.previewCandidateAppId
        root.previewAspect = aspect
        root.previewStartFrame = root.previewCandidateStartFrame
        root.previewTargetFrame = target
        root.previewImageSource = source
        root.previewCandidateIndex = -1
        root.previewCandidateAppId = ""
        root.previewCandidateDesktopId = ""
        const currentTile = root.pointerHovered ? root.launcherAt(pointer.point.position) : null
        root.previewTileHovered = !!currentTile && currentTile.itemIndex === root.previewIndex
        root.previewTransitionDuration = Kirigami.Units.veryLongDuration
        root.previewState = "opening"
        if (root.previewProgress >= 1) root.previewState = "open"
        else root.previewProgress = 1
    }
    function keepPreviewOpen(): void {
        closeTimer.stop()
        if (root.previewState !== "closing") return
        const remaining = Math.max(0, 1 - root.previewProgress)
        root.previewTransitionDuration = Math.round(Kirigami.Units.veryLongDuration * remaining)
        root.previewState = "opening"
        if (root.previewProgress >= 1) root.previewState = "open"
        else root.previewProgress = 1
    }
    function schedulePreviewClose(): void {
        if (root.previewIndex < 0) return
        if (root.previewHovered || root.previewTileHovered) { closeTimer.stop(); return }
        closeTimer.restart()
    }
    function closePreview(immediate): void {
        dwellTimer.stop()
        closeTimer.stop()
        if (root.previewIndex < 0) {
            root.cancelPreviewCandidate()
            return
        }
        if (immediate) root.resetPreview()
        else if (root.previewProgress <= 0) root.resetPreview()
        else {
            root.previewTransitionDuration = Math.round(
                Kirigami.Units.longDuration * Math.max(0, Math.min(1, root.previewProgress)))
            root.previewState = "closing"
            root.previewProgress = 0
        }
    }
    function resetPreview(): void {
        dwellTimer.stop()
        closeTimer.stop()
        const token = root.previewRequest
        const pending = root.previewPendingRequest
        root.previewRequest = 0
        root.previewPendingRequest = 0
        if (root.applicationState && typeof root.applicationState.releaseThumbnail === "function") {
            if (token > 0) root.applicationState.releaseThumbnail(token)
            if (pending > 0 && pending !== token) root.applicationState.releaseThumbnail(pending)
        }
        if ((root.previewIsGroup || root.previewCandidateIsGroup || root.previewGroupDesktopId.length > 0)
                && root.applicationState
                && typeof root.applicationState.clearWindowGroup === "function")
            root.applicationState.clearWindowGroup()
        root.previewState = "idle"
        root.previewIndex = -1
        root.previewAppId = ""
        root.previewAspect = 0
        root.previewProgress = 0
        root.previewImageSource = ""
        root.previewHovered = false
        root.previewTileHovered = false
        root.previewTransitionDuration = Kirigami.Units.veryLongDuration
        root.previewStartFrame = Qt.rect(0, 0, 0, 0)
        root.previewTargetFrame = Qt.rect(0, 0, 0, 0)
        root.previewCandidateIndex = -1
        root.previewCandidateAppId = ""
        root.previewCandidateDesktopId = ""
        root.previewCandidateStartFrame = Qt.rect(0, 0, 0, 0)
        root.previewCandidateIsGroup = false
        root.previewGroupWindows = []
        root.previewGroupIndex = 0
        root.previewSelectedWinId = ""
        root.previewGroupDesktopId = ""
        root.previewSlideDirection = 0
        root.previewPendingSlideDirection = 0
    }
    function checkPreviewValidity(): void {
        const rejected = root.rejectedGroupPreview
        if (rejected && root.previewWindowCount(rejected.appId) !== rejected.count)
            root.rejectedGroupPreview = null
        if (!root.applicationState) { root.resetPreview(); return }
        if (root.previewCandidateIndex >= 0) {
            const candidateCount = root.previewWindowCount(root.previewCandidateAppId)
            if (!root.applicationState.isRunning(root.previewCandidateAppId)
                    || candidateCount === 0
                    || (candidateCount >= 2 && !root.groupPreviewSupported()))
                root.cancelPreviewCandidate()
        }
        if (root.previewIndex >= 0) {
            const count = root.previewWindowCount(root.previewAppId)
            if (!root.applicationState.isRunning(root.previewAppId) || count === 0) {
                root.closePreview(true)
            } else if (count >= 2 && !root.previewIsGroup) {
                if (!root.groupPreviewSupported()) {
                    root.closePreview(true)
                } else if (root.previewGroupDesktopId.length === 0) {
                    // Single-window preview grew into a group: invalidate stale
                    // app-level actions and fetch the exact group snapshot.
                    const desk = root.previewDesktopId(root.previewAppId) || root.previewAppId
                    root.previewGroupDesktopId = desk
                    root.previewImageSource = ""
                    root.previewSelectedWinId = ""
                    root.previewCandidateIndex = root.previewIndex
                    root.previewCandidateAppId = root.previewAppId
                    root.previewCandidateDesktopId = desk
                    root.previewCandidateStartFrame = root.previewStartFrame
                    root.previewCandidateIsGroup = true
                    if (root.previewFixtureWindows && root.previewFixtureWindows.length >= 2)
                        root.applyGroupSnapshot(desk, root.previewFixtureWindows)
                    else if (!root.applicationState.requestWindowGroup(desk))
                        root.closePreview(true)
                }
            }
        }
    }
    function keyboardActivation(item): bool {
        return !!item && item.activeFocus && item.visualFocus
    }
    function normalizedDesktopId(value): string {
        let id = String(value || "")
        while (id.endsWith(".desktop")) id = id.slice(0, -8)
        return id
    }
    function triggerMinimizeReaction(desktopId): void {
        if (!root.applicationState || root.windowMinimizeReaction === "none"
                || root.reducedMotion) return
        const target = normalizedDesktopId(desktopId)
        if (target.length === 0) return
        for (let row = 0; row < root.entries.count; ++row) {
            if (normalizedDesktopId(root.entries.get(row).desktopId) !== target) continue
            root.minimizeTargetIndex = row
            root.minimizeRevision += 1
            return
        }
    }
    Timer {
        id: dwellTimer
        interval: root.previewDwellDuration
        repeat: false
        onTriggered: root.startPreviewCapture()
    }
    Timer {
        id: closeTimer
        interval: root.previewCloseGrace
        repeat: false
        onTriggered: {
            if (!root.previewHovered && !root.previewTileHovered)
                root.closePreview(false)
        }
    }
    Connections {
        target: root.applicationState
        ignoreUnknownSignals: true
        function onRevisionChanged() { root.checkPreviewValidity() }
        function onThumbnailReady(requestId, desktopId, status, source, width, height) {
            root.acceptThumbnail(requestId, desktopId, status, source, width, height)
        }
    }
    onEnabledChanged: {
        if (!root.enabled) {
            root.rejectedGroupPreview = null
            root.resetPreview()
        }
    }
    onPreviewHoveredChanged: if (root.previewHovered) root.keepPreviewOpen()
        else root.schedulePreviewClose()

    // Publish the resting or edge-projected icon rectangles of this dock. KWin
    // animates a minimized window to that rectangle; the adapter sends only what changed.
    function publishMinimizeGeometry(): void {
        if (!root.applicationState
                || typeof root.applicationState.publishMinimizeGeometry !== "function") return
        if (root.publishedScreenName.length > 0 && root.publishedScreenName !== root.screenName) {
            root.applicationState.publishMinimizeGeometry(root.publishedScreenName, [],
                root.publishedVertical)
            root.publishedScreenName = ""
        }
        if (!root.minimizeGeometryEligible || root.screenName.length === 0) {
            if (root.publishedScreenName.length > 0) {
                root.applicationState.publishMinimizeGeometry(root.publishedScreenName, [],
                    root.publishedVertical)
                root.publishedScreenName = ""
            } else if (root.screenName.length > 0) {
                root.applicationState.publishMinimizeGeometry(root.screenName, [], root.vertical)
            }
            return
        }
        const width = root.iconSize
        const height = root.iconSize
        if (width <= 0 || height <= 0) return
        const canProject = root.minimizeGeometryHidden
            && root.screenWidth >= width && root.screenHeight >= height
        const entries = []
        for (let index = 0; index < tiles.count; ++index) {
            const tile = tiles.itemAt(index)
            const entry = root.entries.get(index)
            if (!tile || !entry) continue
            if (root.vertical && root.maximumScroll > 0
                    && (tile.y + tile.height <= 0 || tile.y >= root.height)) continue
            const desktopId = normalizedDesktopId(entry.desktopId)
            if (desktopId.length === 0) continue
            const rx = Math.round(root.screenOriginX + tile.x + (tile.width - width) / 2)
            const ry = Math.round(root.screenOriginY + tile.y + (tile.height - height) / 2)
            if (rx < 0 || ry < 0) continue
            let x = rx
            let y = ry
            if (canProject) {
                if (root.dockEdge === "bottom") {
                    x = Math.max(0, Math.min(Math.round(root.screenWidth - width), rx))
                    y = Math.round(root.screenHeight - height)
                } else if (root.dockEdge === "left") {
                    x = 0
                    y = Math.max(0, Math.min(Math.round(root.screenHeight - height), ry))
                } else if (root.dockEdge === "right") {
                    x = Math.round(root.screenWidth - width)
                    y = Math.max(0, Math.min(Math.round(root.screenHeight - height), ry))
                }
            }
            if (x < 0 || y < 0) continue
            entries.push({desktopId, x, y, width, height})
        }
        root.applicationState.publishMinimizeGeometry(root.screenName, entries, root.vertical)
        root.publishedScreenName = entries.length > 0 ? root.screenName : ""
        root.publishedVertical = root.vertical
    }
    Timer {
        id: geometryTimer
        interval: 0
        repeat: false
        onTriggered: root.publishMinimizeGeometry()
    }
    function itemForId(appId: string): Item {
        for (let index = 0; index < tiles.count; ++index) {
            const item = tiles.itemAt(index) as PunchiDockTile
            if (item && item.appId === appId) return item
        }
        return null
    }
    function focusItem(index) {
        if (index < 0 || index >= tiles.count)
            return false
        root.currentIndex = index
        if (vertical && maximumScroll > 0) {
            scrollPositionChangedByUser = true
            const start = topPadding + index * (itemSize + itemSpacing)
            const end = start + itemSize + bottomContentPadding
            if (start - padding < scrollOffset) scrollOffset = Math.max(0, start - padding)
            else if (end + padding > scrollOffset + height)
                scrollOffset = Math.min(maximumScroll, end + padding - height)
        }
        root.keyboardNavigationRequested = true
        tiles.itemAt(index).forceActiveFocus(Qt.TabFocusReason)
        return true
    }
    function releaseKeyboardNavigation(): void {
        keyboardNavigationRequested = false
        keyboardFocusId = ""
    }
    function restoreKeyboardFocus(): void {
        if (!restoreRemovedFocus) return
        restoreRemovedFocus = false
        if (!focusItem(Math.min(keyboardFocusIndex, itemCount - 1))) keyboardFocusId = ""
    }
    function reconcileKeyboardFocus(): void {
        if (!keyboardFocusId) return
        for (let row = 0; row < entries.count; ++row)
            if (entries.get(row).appId === keyboardFocusId) return
        restoreRemovedFocus = true
        currentIndex = Math.min(keyboardFocusIndex, entries.count - 1)
        Qt.callLater(root.restoreKeyboardFocus)
    }
    function clearKeyboardFocusIdentity(): void {
        if (restoreRemovedFocus) return
        for (let row = 0; row < tiles.count; ++row) {
            const tile = tiles.itemAt(row) as PunchiDockTile
            if (tile && tile.activeFocus && tile.visualFocus) { keyboardFocusId = tile.appId; return }
        }
        keyboardFocusId = ""
    }

    function launcherAt(position: point): PunchiDockTile {
        // Reverse paint order; map through the real scale/translation before
        // testing the same containment mask used by the interactive control.
        for (let i = tiles.count - 1; i >= 0; --i) {
            const tile = tiles.itemAt(i) as PunchiDockTile
            if (tile && tile.visible && tile.enabled
                    && tile.contains(tile.mapFromItem(root, position.x, position.y)))
                return tile
        }
        return null
    }
    // The pointer opens the menu at its click point; the keyboard opens the
    // focused tile's own menu at the tile centre.
    function openTileContextMenu(tile): void {
        if (!tile) return
        const center = tile.mapToItem(root, tile.width / 2, tile.height / 2)
        root.contextMenuRequested(tile, tile.appId, tile.title, center)
    }

    onItemCountChanged: {
        if (vertical) {
            scrollPositionChangedByUser = false
            Qt.callLater(function() { root.scrollOffset = root.centeredScrollOffset })
        }
        if (root.currentIndex >= root.itemCount)
            root.currentIndex = root.itemCount - 1
        reconcileKeyboardFocus()
        geometryTimer.restart()
    }

    // Observe rendered bounds without feeding them back into logical centers.
    // This bounded scan follows declarative transforms, including exit progress.
    readonly property rect renderedBounds: {
        let left = vertical ? leftPadding - padding : waveSideReserve
        let right = vertical ? leftPadding + itemSize + padding : width - waveSideReserve
        let top = vertical ? topPadding - padding : waveTopReserve
        let bottom = vertical ? height - waveSideReserve : height
        for (let i = 0; i < tiles.count; ++i) {
            const tile = tiles.itemAt(i) as PunchiDockTile
            if (!tile) continue
            const centerX = tile.x + tile.width / 2 + tile.iconOffsetX
            const halfWidth = tile.width * tile.visualIconScale / 2
            left = Math.min(left, centerX - halfWidth - padding)
            right = Math.max(right, centerX + halfWidth + padding)
            top = Math.min(top, tile.iconTopCenter.y - padding
                - Math.max(0, tile.itemSize - tile.iconSize) * tile.visualIconScale / 2)
            if (vertical) bottom = Math.max(bottom, tile.iconTopCenter.y
                + tile.iconSize * tile.visualIconScale + padding + bottomContentPadding)
        }
        if (vertical && maximumScroll > 0) {
            top = Math.max(0, top)
            bottom = Math.min(height, bottom)
        }
        return Qt.rect(left, top, right - left, bottom - top)
    }
    readonly property rect surfaceBounds: vertical
        ? Qt.rect(leftPadding - padding, renderedBounds.y, itemSize + padding * 2, renderedBounds.height)
        : Qt.rect(renderedBounds.x, waveTopReserve, renderedBounds.width,
                  height - waveTopReserve - waveBottomReserve)
    readonly property rect interactionBounds: renderedBounds

    // Exclude unused tooltip/bounce headroom, while covering raised launchers.
    // The window captures this extent once per slide, not on each animation frame.
    function measureSlideTravelHeight(): real {
        return Math.ceil(Math.max(1, vertical ? interactionBounds.width : interactionBounds.height))
    }

    background: PunchiAntialiasedSurface {
        objectName: "dock-surface"
        x: root.surfaceBounds.x
        y: root.surfaceBounds.y
        width: root.surfaceBounds.width
        height: root.surfaceBounds.height
        Rectangle {
            anchors.fill: parent
            radius: root.surfaceRadius
            color: root.palette.window
            border.width: root.metrics.borderWidth
            border.color: root.palette.mid
        }
    }

    contentItem: Item {}

    // Stable logical centers; visual controls are parented to the full surface
    // so their raised/scaled hit targets remain reachable outside base cells.
    Repeater {
        id: tiles
        model: root.entries
        delegate: PunchiDockTile {
            id: tile
            tooltipsEnabled: !root.contextMenuOpen && !root.previewActive && !root.fileDragActive
            dropTarget: root.fileDragActive && root.dropAppId === appId && root.acceptsDrop(appId)
            dropRejected: root.fileDragActive && !root.acceptsDrop(appId)
            required property int index
            onIndexChanged: if (activeFocus) root.currentIndex = index
            onActiveFocusChanged: {
                if (activeFocus) root.currentIndex = index
                if (activeFocus && visualFocus) {
                    root.keyboardFocusId = appId; root.keyboardFocusIndex = index
                }
                else Qt.callLater(root.clearKeyboardFocusIdentity)
            }
            onVisualFocusChanged: {
                if (activeFocus && visualFocus) {
                    root.keyboardFocusId = appId; root.keyboardFocusIndex = index
                }
                else Qt.callLater(root.clearKeyboardFocusIdentity)
            }
            onFocusReasonChanged: {
                if (activeFocus && (focusReason === Qt.TabFocusReason
                    || focusReason === Qt.BacktabFocusReason || focusReason === Qt.ShortcutFocusReason))
                    root.keyboardNavigationRequested = true
            }
            required appId
            itemIndex: index
            minimizeMode: root.windowMinimizeReaction
            minimizeTargetIndex: root.minimizeTargetIndex
            minimizeRevision: root.minimizeRevision
            parent: root
            x: root.leftPadding + (root.vertical ? 0 : index * (root.itemSize + root.itemSpacing))
                + (root.vertical || root.previewIndex < 0 ? 0
                    : index < root.previewIndex ? 0
                    : index === root.previewIndex ? root.previewLeftExtra
                    : root.previewLeftExtra + root.previewRightExtra)
            y: root.topPadding + (root.vertical ? index * (root.itemSize + root.itemSpacing) - root.scrollOffset : 0)
            readonly property real axisCenter: root.vertical
                ? root.topPadding + index * (root.itemSize + root.itemSpacing) + height / 2
                : root.leftPadding + index * (root.itemSize + root.itemSpacing) + width / 2
            width: root.itemSize
            height: root.itemSize
            objectName: "launcher-" + appId
            itemSize: root.itemSize
            iconSize: root.iconSize
            maximumIconScale: root.boundedIconScale
            containerOpen: tile.appId.length > 0 && tile.appId === root.openContainerId
            running: {
                if (!root.applicationState) return false
                const revision = root.applicationState.revision
                return root.applicationState.isRunning(tile.appId)
            }
            iconSource: {
                if (tile.iconName !== "application-x-executable") return ""
                if (!root.applicationState || typeof root.applicationState.iconSource !== "function")
                    return ""
                const revision = root.applicationState.revision
                return root.applicationState.iconSource(tile.appId)
            }
            updateCount: {
                if (!root.updateState) return 0
                const revision = root.updateState.revision
                return root.updateState.badgeCount(tile.appId)
            }
            updateSecurityCount: {
                if (!root.updateState) return 0
                const revision = root.updateState.revision
                return root.updateState.badgeSecurityCount(tile.appId)
            }
            updateApplying: {
                if (!root.updateState) return false
                const revision = root.updateState.revision
                return root.updateState.badgeApplying(tile.appId)
            }
            magnificationEnabled: root.magnificationEnabled
            reducedMotion: root.reducedMotion || !root.visible || !root.enabled
            clickDuration: tile.appId.startsWith("item:") ? 0 : root.clickDuration
            previewFade: root.previewIndex === index ? 1 - root.previewIconOpacity : 0
            dockEdge: root.dockEdge
            targetIconScale: wave.scaleAt(tile.axisCenter, tile.index)
            axisOffset: wave.shiftAt(tile.axisCenter)

            onActivated: {
                root.currentIndex = tile.index
                root.itemActivated(tile.appId)
            }
            onPointerPressed: root.releaseKeyboardNavigation()
            onHoveredChanged: root.updatePreviewFromPointer()

            Keys.onLeftPressed: {
                if (!root.vertical && root.previewIsGroup && root.previewIndex === tile.index) {
                    root.selectGroupIndex(root.previewGroupIndex - 1, -1)
                    return
                }
                if (!root.vertical) root.focusItem((tile.index + tiles.count - 1) % tiles.count)
            }
            Keys.onRightPressed: {
                if (!root.vertical && root.previewIsGroup && root.previewIndex === tile.index) {
                    root.selectGroupIndex(root.previewGroupIndex + 1, 1)
                    return
                }
                if (!root.vertical) root.focusItem((tile.index + 1) % tiles.count)
            }
            Keys.onUpPressed: {
                if (root.vertical) {
                    root.focusItem((tile.index + tiles.count - 1) % tiles.count)
                } else if (root.previewIndex < 0 && root.canPreview(tile)) {
                    root.previewCandidateIndex = tile.index
                    root.previewCandidateAppId = tile.appId
                    root.previewCandidateDesktopId = root.previewDesktopId(tile.appId)
                    root.startPreviewCapture()
                }
            }
            Keys.onDownPressed: if (root.vertical) root.focusItem((tile.index + 1) % tiles.count)
            Keys.onReturnPressed: function(event) {
                if (root.previewIsGroup && root.previewIndex === tile.index) {
                    const desk = root.previewGroupDesktopId
                    const win = root.previewSelectedWinId
                    root.resetPreview()
                    if (desk.length > 0 && win.length > 0) {
                        if (root.applicationState && typeof root.applicationState.activateExactWindow === "function")
                            root.applicationState.activateExactWindow(desk, win)
                        root.exactWindowActivated(desk, win)
                    }
                    event.accepted = true
                    return
                }
                // Leave normal Return activation to PunchiDockTile so it fires
                // once with its click feedback intact.
                event.accepted = false
            }
            Keys.onEscapePressed: {
                if (root.previewIndex >= 0) {
                    root.closePreview(true)
                    return
                }
                root.closeRequested()
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Menu
                        || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
                    root.openTileContextMenu(tile)
                    event.accepted = true
                }
            }
        }
    }
    PunchiDockWindowPreview {
        id: preview
        parent: root
        paletteValue: root.palette
        startFrame: {
            if (root.previewState === "closing"
                    && root.previewIndex >= 0 && root.previewIndex < tiles.count) {
                const targetTile = tiles.itemAt(root.previewIndex) as PunchiDockTile
                if (targetTile) {
                    const live = root.renderedPreviewFrame(targetTile)
                    return Qt.rect(live.x - root.previewLeftExtra, live.y, live.width, live.height)
                }
            }
            return root.previewStartFrame
        }
        targetFrame: root.previewTargetFrame
        progress: root.previewProgress
        sideLeft: root.previewLeftExtra
        sideRight: root.previewRightExtra
        source: root.previewImageSource
        windowTitle: root.previewCurrentWindow ? String(root.previewCurrentWindow.title || "") : ""
        selectedDesktopId: root.previewGroupDesktopId
        selectedWinId: root.previewSelectedWinId
        groupCount: root.previewGroupWindows.length
        groupIndex: root.previewGroupIndex
        indicatorReserve: root.previewIndicatorReserve
        showArrows: root.previewShowArrows
        reducedMotion: root.reducedMotion
        closable: {
            if (root.previewIsGroup) {
                return !!(root.previewCurrentWindow && root.previewCurrentWindow.closable === true)
            }
            const revision = root.applicationState ? root.applicationState.revision : 0
            if (revision < -1 || root.previewAppId.length === 0 || !root.applicationState
                    || typeof root.applicationState.windowActions !== "function")
                return false
            const desktopId = root.previewDesktopId(root.previewAppId) || root.previewAppId
            const actions = root.applicationState.windowActions(desktopId)
            return !!(actions && actions.closable)
        }
        onHoveredChanged: root.previewHovered = preview.hovered
        onPrevRequested: root.selectGroupIndex(root.previewGroupIndex - 1, -1)
        onNextRequested: root.selectGroupIndex(root.previewGroupIndex + 1, 1)
        onStepRequested: delta => root.selectGroupIndex(root.previewGroupIndex + delta, delta > 0 ? 1 : -1)
        onSelectIndexRequested: idx => root.selectGroupIndex(idx, idx > root.previewGroupIndex ? 1 : -1)
        onExactActivated: (desktopId, winId) => {
            if (root.previewPendingSlideDirection !== 0
                    || desktopId !== root.previewGroupDesktopId
                    || winId !== root.previewSelectedWinId) return
            root.resetPreview()
            if (desktopId.length > 0 && winId.length > 0) {
                if (root.applicationState && typeof root.applicationState.activateExactWindow === "function")
                    root.applicationState.activateExactWindow(desktopId, winId)
                root.exactWindowActivated(desktopId, winId)
            }
        }
        onActivated: {
            const appId = root.previewAppId
            root.resetPreview()
            root.itemActivated(appId)
        }
        onNewWindowRequested: {
            const appId = root.previewAppId
            root.resetPreview()
            root.itemNewWindowRequested(appId)
        }
        onContextMenuRequested: {
            const appId = root.previewAppId
            const tile = root.previewIndex >= 0 ? tiles.itemAt(root.previewIndex) : null
            const title = root.previewIndex >= 0 && root.previewIndex < root.entries.count
                ? String(root.entries.get(root.previewIndex).title || "") : ""
            root.resetPreview()
            root.contextMenuRequested(tile || root, appId, title, Qt.point(0, 0))
        }
        onExactCloseRequested: (desktopId, winId) => {
            if (root.previewPendingSlideDirection !== 0
                    || desktopId !== root.previewGroupDesktopId
                    || winId !== root.previewSelectedWinId) return
            if (desktopId.length > 0 && winId.length > 0) {
                if (root.applicationState && typeof root.applicationState.closeExactWindow === "function")
                    root.applicationState.closeExactWindow(desktopId, winId)
                root.exactWindowCloseRequested(desktopId, winId)
            }
        }
        onCloseWindowRequested: {
            const appId = root.previewAppId
            root.resetPreview()
            root.itemCloseRequested(appId)
        }
        onImageFailed: {
            if (root.previewIsGroup) root.previewImageSource = ""
            else root.closePreview(true)
        }
    }

}
