// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "RadialGeometry.js" as RadialGeometry
import "RadialMotion.js" as RadialMotion
import "RadialPreferences.js" as RadialPreferences
import "RadialStrings.js" as RadialStrings

// Complete bounded radial window switcher surface (Phases 4-6).
FocusScope {
    id: root
    objectName: "punchiRadialSurface"

    property var model: null
    property int currentIndex: 0
    property rect screenGeometry: Qt.rect(0, 0, 1280, 720)
    property bool canClose: false
    property bool noModifierGrab: false
    property bool reducedMotion: Kirigami.Units.shortDuration <= 0
    property var preferences: RadialPreferences.DEFAULTS
    property string closeTooltipText: RadialStrings.text("closeWindow", Qt.locale().name)
    property string minimizedTooltipText: RadialStrings.text("minimizedWindow", Qt.locale().name)
    property string decorationClosePath: ""
    property size decorationButtonSize: Qt.size(16, 16)

    signal indexRequested(int index)
    signal activationRequested(int index)
    signal closeRequested(int index)

    readonly property var prefs: RadialPreferences.normalizePreferences(root.preferences)
    readonly property bool motionEnabled: !root.reducedMotion && Kirigami.Units.shortDuration > 0
    readonly property var metrics: RadialGeometry.computeMetrics(
        root.screenGeometry.width, root.screenGeometry.height,
        Kirigami.Units.gridUnit, prefs.size)

    // Reactive row count tracking both QAbstractItemModel (rowCount()) and ListModel (count).
    property int modelRevision: 0
    readonly property int totalCount: {
        void(modelRevision)
        if (!root.model)
            return 0
        if (typeof root.model.rowCount === "function")
            return Math.max(0, Number(root.model.rowCount()) || 0)
        if (typeof root.model.count === "number")
            return Math.max(0, root.model.count)
        return 0
    }
    readonly property int safeCurrentIndex: totalCount > 0
        ? Math.max(0, Math.min(root.currentIndex, totalCount - 1)) : -1
    readonly property var activePageInfo: RadialGeometry.pageForGlobalIndex(
        totalCount, prefs.capacity, Math.max(0, safeCurrentIndex))
    readonly property var dotsModel: prefs.showPageDots
        ? RadialGeometry.visibleDots(activePageInfo.pageCount, activePageInfo.pageIndex, RadialGeometry.MAX_DOTS)
        : []

    // Outgoing page state (at most 1 outgoing page during a brief 130 ms cross-fade).
    property int previousPageIndex: -1
    property int outgoingPageStart: 0
    property int outgoingPageCount: 0
    property bool outgoingActive: false

    // Deliberate pointer movement tracking so stationary cursor never steals initial keyboard selection.
    property bool pointerOriginCaptured: false
    property real pointerOriginX: 0
    property real pointerOriginY: 0
    property bool pointerDeliberate: false
    property int hoveredSlot: -1
    property bool closeHoverReady: false
    property string closePendingWindowId: ""
    property int closePendingGlobalIndex: -1

    // Punchi Orbit. The displayed angle is continuous; the visual angle stays at
    // the selected rest position until the first open alignment has been applied.
    property real displayedRingAngle: 0
    property real ringAngleTarget: 0
    property real outgoingRingAngle: 0
    property bool ringMotionReady: false
    property bool ringOpened: false
    property int orbitCountSeen: -1
    property int pendingTieSign: 0
    property int orbitIndexSeen: -2
    property int orbitPageSeen: -2
    property string orbitModeSeen: ""
    property real lastPointerX: 0
    property real lastPointerY: 0
    property bool lastPointerValid: false
    // Pointer navigation holds the current transform, including mid-turn.
    property bool pointerOwnsRing: false
    property int pointerRequest: -1

    // Diagnostics & test hooks for bounded delegate verification.
    readonly property int activeDelegateCount: currentLayer.instantiatedCount
        + (outgoingLayer.visible ? outgoingLayer.instantiatedCount : 0)

    implicitWidth: metrics.canvasSide
    implicitHeight: metrics.canvasSide
    width: metrics.canvasSide
    height: metrics.canvasSide
    focus: true

    // Single-owner entry fade (snaps to 1.0 under reduced motion).
    opacity: root.motionEnabled ? 0.0 : 1.0
    Component.onCompleted: {
        previousPageIndex = activePageInfo.pageIndex
        if (root.motionEnabled)
            enterFade.start()
        else
            opacity = 1.0
        root.updateOrbitAngle()
        root.ringMotionReady = true
        // The host assigns currentIndex after this handler returns. Stay in the
        // opening snap until that assignment has been applied.
        Qt.callLater(function() {
            if (!root)
                return
            root.updateOrbitAngle()
            root.ringOpened = root.totalCount > 0
        })
    }
    Component.onDestruction: {
        closeHoverTimer.stop()
        pageCrossFade.stop()
        enterFade.stop()
        outgoingActive = false
    }

    NumberAnimation {
        id: enterFade
        target: root
        property: "opacity"
        from: 0.0
        to: 1.0
        duration: RadialMotion.scaledDuration(
            RadialMotion.FADE_ENTER_MS, Kirigami.Units.shortDuration, root.motionEnabled)
        easing.type: Easing.OutCubic
    }

    Connections {
        target: root.model
        ignoreUnknownSignals: true
        function onRowsInserted(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onRowsMoved(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onRowsRemoved(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onModelReset(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onLayoutChanged(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onCountChanged(): void { root.modelRevision += 1; root.cancelHoverClose() }
        function onDataChanged(): void { root.modelRevision += 1 }
    }

    onActivePageInfoChanged: {
        const nextPage = activePageInfo.pageIndex
        if (previousPageIndex >= 0 && nextPage !== previousPageIndex) {
            cancelHoverClose()
            hoveredSlot = -1
            if (root.motionEnabled && prefs.animatePageTransitions && totalCount > 0) {
                const prevRange = RadialGeometry.pageRange(totalCount, prefs.capacity, previousPageIndex)
                outgoingPageStart = prevRange.start
                outgoingPageCount = prevRange.count
                outgoingActive = prevRange.count > 0
                outgoingLayer.opacity = 1.0
                currentLayer.opacity = 0.0
                pageCrossFade.restart()
            } else {
                outgoingActive = false
                outgoingPageCount = 0
                currentLayer.opacity = 1.0
            }
        }
        previousPageIndex = nextPage
        root.updateOrbitAngle()
    }

    onCurrentIndexChanged: root.updateOrbitAngle()

    ParallelAnimation {
        id: pageCrossFade
        NumberAnimation {
            target: outgoingLayer
            property: "opacity"
            to: 0.0
            duration: RadialMotion.scaledDuration(
                RadialMotion.PAGE_TRANSITION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: currentLayer
            property: "opacity"
            to: 1.0
            duration: RadialMotion.scaledDuration(
                RadialMotion.PAGE_TRANSITION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
            easing.type: Easing.OutCubic
        }
        onFinished: {
            root.outgoingActive = false
            root.outgoingPageCount = 0
        }
    }

    function isValidWindowId(windowId: string): bool {
        return typeof windowId === "string" && windowId.trim().length > 0
    }

    function cancelHoverClose(): void {
        closeHoverTimer.stop()
        closeHoverReady = false
        closePendingWindowId = ""
        closePendingGlobalIndex = -1
        ringPointerArea.clearPress()
    }

    function scheduleHoverCloseForSlot(slot: int): void {
        cancelHoverClose()
        if (!root.canClose || slot < 0)
            return
        const meta = currentLayer.slotMetadata(slot)
        if (!meta || !meta.closeable || !root.isValidWindowId(meta.windowId))
            return
        closePendingWindowId = meta.windowId
        closePendingGlobalIndex = meta.globalIndex
        closeHoverTimer.restart()
    }

    function dispatchSafeClose(slot: int, expectedWindowId: string): void {
        if (!root.canClose || currentLayer.pageSyncPending || root.totalCount <= 0)
            return
        if (!root.isValidWindowId(expectedWindowId))
            return
        const meta = currentLayer.slotMetadata(slot)
        if (!meta || !meta.closeable || !root.isValidWindowId(meta.windowId))
            return
        if (meta.globalIndex !== root.activePageInfo.start + slot || meta.globalIndex >= root.totalCount)
            return
        if (meta.windowId !== expectedWindowId)
            return
        cancelHoverClose()
        root.closeRequested(meta.globalIndex)
    }

    Timer {
        id: closeHoverTimer
        interval: RadialMotion.CLOSE_HOVER_DELAY_MS
        repeat: false
        onTriggered: {
            if (root.hoveredSlot < 0 || !root.canClose)
                return
            const meta = currentLayer.slotMetadata(root.hoveredSlot)
            if (!meta || !meta.closeable || !root.isValidWindowId(meta.windowId))
                return
            if (meta.globalIndex === root.closePendingGlobalIndex
                    && meta.windowId === root.closePendingWindowId) {
                root.closeHoverReady = true
            }
        }
    }

    readonly property real ringRestAngle: {
        if (!prefs || prefs.ringMode !== "rotating")
            return 0
        const info = RadialGeometry.pageForGlobalIndex(
            totalCount, prefs.capacity, Math.max(0, safeCurrentIndex))
        if (info.count <= 1 || info.localIndex < 0)
            return 0
        return RadialGeometry.restAngleForSlot(info.localIndex, info.count)
    }
    readonly property real visualRingAngle: prefs.ringMode !== "rotating"
        ? 0
        : (ringMotionReady ? displayedRingAngle : ringRestAngle)

    NumberAnimation {
        id: ringAngleAnimation
        target: root
        property: "displayedRingAngle"
        duration: RadialMotion.scaledDuration(
            RadialMotion.RING_ROTATION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
        easing.type: Easing.OutCubic
    }

    function consumeTieSign(fromIndex, toIndex): int {
        if (root.pendingTieSign !== 0) {
            const sign = root.pendingTieSign
            root.pendingTieSign = 0
            return sign
        }
        return toIndex >= fromIndex ? 1 : -1
    }

    function requestSelection(index, tieSign): void {
        if (index === root.safeCurrentIndex) {
            root.pendingTieSign = 0
            return
        }
        root.pendingTieSign = tieSign
        root.indexRequested(index)
    }

    function holdRing(): void {
        if (root.prefs.ringMode !== "rotating") return
        ringAngleAnimation.stop()
        root.ringAngleTarget = root.displayedRingAngle
        root.pointerOwnsRing = true
    }

    function selectByPointer(index: int): void {
        root.pointerRequest = index
        root.requestSelection(index, 1)
    }

    function releaseRing(): void {
        root.pointerRequest = -1
        root.pointerOwnsRing = false
        root.hoveredSlot = -1
        root.cancelHoverClose()
        root.pointerDeliberate = false
        root.pointerOriginCaptured = root.lastPointerValid
        root.pointerOriginX = root.lastPointerX
        root.pointerOriginY = root.lastPointerY
    }

    function applyRingAngle(target: real, animated: bool): void {
        ringAngleAnimation.stop()
        root.ringAngleTarget = target
        if (!animated || !root.ringMotionReady || Math.abs(root.displayedRingAngle - target) < 1e-5) {
            root.displayedRingAngle = target
            return
        }
        ringAngleAnimation.from = root.displayedRingAngle
        ringAngleAnimation.to = target
        ringAngleAnimation.start()
    }

    function updateOrbitAngle(): void {
        if (!root.prefs || root.prefs.capacity === undefined)
            return
        const info = RadialGeometry.pageForGlobalIndex(
            root.totalCount, root.prefs.capacity, Math.max(0, root.safeCurrentIndex))
        if (!info || info.pageIndex === undefined)
            return
        const pageChanged = root.orbitPageSeen >= 0 && info.pageIndex !== root.orbitPageSeen
        const indexChanged = root.orbitIndexSeen >= 0 && root.safeCurrentIndex !== root.orbitIndexSeen
        const tie = indexChanged ? root.consumeTieSign(root.orbitIndexSeen, root.safeCurrentIndex) : 1
        const rotating = root.prefs.ringMode === "rotating"
        const countChanged = root.orbitCountSeen !== info.count
        const rest = rotating ? RadialGeometry.restAngleForSlot(info.localIndex, info.count) : 0
        const opening = !root.ringOpened && !root.pointerOwnsRing
        const modeChanged = root.orbitModeSeen !== root.prefs.ringMode
        if (pageChanged && root.ringOpened)
            root.outgoingRingAngle = root.visualRingAngle
        if (opening || pageChanged || modeChanged || countChanged) {
            if (rotating || root.pointerOwnsRing)
                root.releaseRing()
            root.applyRingAngle(rest, false)
        } else if (rotating && indexChanged && root.pointerRequest !== root.safeCurrentIndex) {
            // KWin delivers both Tab and native wheel navigation as index changes.
            root.releaseRing()
            root.applyRingAngle(RadialGeometry.nearestEquivalentAngle(root.displayedRingAngle, rest, tie),
                                root.motionEnabled)
        }
        if (indexChanged) root.pointerRequest = -1
        root.orbitCountSeen = info.count
        root.orbitModeSeen = root.prefs.ringMode
        root.orbitIndexSeen = root.safeCurrentIndex
        root.orbitPageSeen = info.pageIndex
    }

    onPreferencesChanged: root.updateOrbitAngle()
    onMotionEnabledChanged: {
        if (!root.motionEnabled && root.ringMotionReady)
            root.applyRingAngle(root.ringAngleTarget, false)
    }

    readonly property var selectedMeta: {
        void(modelRevision)
        void(activePageInfo)
        if (activePageInfo.localIndex < 0)
            return null
        return currentLayer.slotMetadata(activePageInfo.localIndex)
    }
    readonly property string selectedCaption: selectedMeta ? selectedMeta.caption : ""
    readonly property string selectedAppName: selectedMeta ? selectedMeta.applicationName : ""

    onSelectedCaptionChanged: {
        if (root.motionEnabled && root.prefs.animateCenterTransitions && root.totalCount > 0) {
            centerContentFade.restart()
        } else {
            centerContentFade.stop()
            centerContent.opacity = 1.0
        }
    }

    Accessible.role: Accessible.Pane
    Accessible.name: selectedCaption.length > 0 ? ("Punchi Radial: " + selectedCaption) : "Punchi Radial"

    // Outgoing page layer (brief cross-fade, immediately cleared on settle).
    RadialPageLayer {
        id: outgoingLayer
        objectName: "punchiRadialOutgoingLayer"
        visible: root.outgoingActive && root.outgoingPageCount > 0
        sourceModel: outgoingLayer.visible ? root.model : null
        pageStart: root.outgoingPageStart
        pageCount: root.outgoingPageCount
        selectedGlobalIndex: -1
        hoveredSlot: -1
        closeReady: false
        canClose: false
        interactive: false
        motionEnabled: false
        hoverAnimation: "none"
        metrics: root.metrics
        ringRotation: root.outgoingRingAngle
    }

    // Active page ring (<= 10 sector delegates).
    RadialPageLayer {
        id: currentLayer
        objectName: "punchiRadialCurrentLayer"
        visible: root.totalCount > 0
        sourceModel: root.totalCount > 0 ? root.model : null
        pageStart: root.activePageInfo.start
        pageCount: root.activePageInfo.count
        selectedGlobalIndex: root.safeCurrentIndex
        hoveredSlot: root.hoveredSlot
        closeReady: root.closeHoverReady
        canClose: root.canClose
        interactive: true
        motionEnabled: root.motionEnabled
        hoverAnimation: root.prefs.hoverAnimation
        metrics: root.metrics
        closeTooltipText: root.closeTooltipText
        minimizedTooltipText: root.minimizedTooltipText
        decorationClosePath: root.decorationClosePath
        decorationButtonSize: root.decorationButtonSize
        ringRotation: root.visualRingAngle
        orbitMode: root.prefs.ringMode === "rotating" && !root.pointerOwnsRing
        onCloseButtonClicked: function(globalIndex, windowId) {
            const slot = globalIndex - root.activePageInfo.start
            root.dispatchSafeClose(slot, windowId)
        }
    }

    function ringSlotAt(x: real, y: real): int {
        if (!root.enabled || currentLayer.pageSyncPending)
            return -1
        return RadialGeometry.hitTestSector(x, y, root.metrics.center, root.metrics.center,
            root.metrics.innerRadius, root.metrics.outerRadius, root.activePageInfo.count,
            root.visualRingAngle)
    }

    // HoverHandler stays active even when the pointer moves onto a sector's close
    // button, preventing the button from vanishing on hover while keeping
    // stationary-cursor protection (deliberate movement >= 4 logical px required).
    HoverHandler {
        id: ringHoverHandler
        target: root
        cursorShape: hovered && root.ringSlotAt(point.position.x, point.position.y) >= 0
            ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPointChanged: {
            const p = point.position
            // A ring transform can re-emit the same point. That is not movement
            // and must not select the sector that rotated underneath.
            if (root.lastPointerValid
                    && Math.hypot(p.x - root.lastPointerX, p.y - root.lastPointerY) < 0.5)
                return
            root.lastPointerX = p.x
            root.lastPointerY = p.y
            root.lastPointerValid = true
            if (!root.pointerOriginCaptured) {
                root.pointerOriginCaptured = true
                root.pointerOriginX = p.x
                root.pointerOriginY = p.y
                return
            }
            if (ringPointerArea.pressed || point.pressedButtons !== Qt.NoButton) return
            if (!root.pointerDeliberate) {
                const threshold = root.prefs.ringMode === "rotating" ? 8 : 4
                if (Math.hypot(p.x - root.pointerOriginX, p.y - root.pointerOriginY) < threshold)
                    return
                root.pointerDeliberate = true
            }
            const slot = root.ringSlotAt(p.x, p.y)
            if (slot !== root.hoveredSlot) {
                root.hoveredSlot = slot
                if (slot >= 0) {
                    root.holdRing()
                    const globalIdx = RadialGeometry.globalIndexForSlot(
                        root.totalCount, root.prefs.capacity, root.activePageInfo.pageIndex, slot)
                    if (globalIdx >= 0 && globalIdx !== root.safeCurrentIndex)
                        root.selectByPointer(globalIdx)
                    root.scheduleHoverCloseForSlot(slot)
                } else {
                    root.cancelHoverClose()
                }
            }
        }
        onHoveredChanged: {
            if (!hovered) {
                root.hoveredSlot = -1
                root.cancelHoverClose()
            }
        }
    }

    // Click layer over the ring (below the close buttons which sit at z: 4).
    MouseArea {
        id: ringPointerArea
        objectName: "punchiRadialPointerArea"
        anchors.fill: parent
        z: -1
        hoverEnabled: false
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton

        property int pressedSlot: -1
        property int pressedIndex: -1
        property int pressedRevision: -1
        property string pressedId: ""

        function clearPress(): void {
            pressedSlot = -1
            pressedIndex = -1
            pressedId = ""
        }

        onPressed: function(mouse) {
            clearPress()
            const slot = root.ringSlotAt(mouse.x, mouse.y)
            const meta = currentLayer.slotMetadata(slot)
            if (!meta || (mouse.button === Qt.MiddleButton && !meta.closeable))
                return
            root.holdRing()
            pressedSlot = slot
            pressedRevision = root.modelRevision
            pressedIndex = meta.globalIndex
            pressedId = meta.windowId
        }
        onCanceled: clearPress()
        onClicked: function(mouse) {
            const slot = root.ringSlotAt(mouse.x, mouse.y)
            const meta = currentLayer.slotMetadata(slot)
            const index = pressedIndex
            const idAtPress = pressedId
            const matches = meta && slot === pressedSlot && index === meta.globalIndex
                && index === root.activePageInfo.start + slot && index < root.totalCount
                && idAtPress === meta.windowId
                && (root.isValidWindowId(idAtPress) || pressedRevision === root.modelRevision)
            clearPress()
            if (!matches) return
            if (mouse.button === Qt.MiddleButton)
                root.dispatchSafeClose(slot, idAtPress)
            else if (root.noModifierGrab || index === root.safeCurrentIndex)
                root.activationRequested(index)
            else
                root.selectByPointer(index)
        }
    }

    // Central circular hub: application name (when reliable), window title, and capped page dots.
    Rectangle {
        id: centerHub
        objectName: "punchiRadialCenterHub"
        readonly property real diameter: Math.max(Kirigami.Units.gridUnit * 6, root.metrics.innerRadius * 1.88)
        width: Math.round(diameter)
        height: Math.round(diameter)
        radius: Math.round(width / 2)
        anchors.centerIn: parent
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.94)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)

        NumberAnimation {
            id: centerContentFade
            target: centerContent
            property: "opacity"
            from: 0.55
            to: 1.0
            duration: RadialMotion.scaledDuration(
                RadialMotion.CENTER_TRANSITION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
            easing.type: Easing.OutCubic
        }

        ColumnLayout {
            id: centerContent
            anchors.centerIn: parent
            width: Math.round(centerHub.width * 0.78)
            spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing * 0.6))

            PlasmaComponents3.Label {
                id: appNameLabel
                objectName: "punchiRadialAppName"
                Layout.fillWidth: true
                visible: root.totalCount > 0 && root.prefs.showApplicationName
                    && root.selectedAppName.length > 0
                text: root.selectedAppName
                textFormat: Text.PlainText
                font.family: Kirigami.Theme.smallFont.family
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: Kirigami.Theme.highlightColor
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            PlasmaComponents3.Label {
                id: titleLabel
                objectName: "punchiRadialTitle"
                Layout.fillWidth: true
                visible: root.totalCount === 0 || root.prefs.showWindowTitle
                text: root.totalCount > 0 ? root.selectedCaption : RadialStrings.text("noOpenWindows", Qt.locale().name)
                textFormat: Text.PlainText
                font: root.totalCount > 0 ? Kirigami.Theme.defaultFont : Kirigami.Theme.smallFont
                color: root.totalCount > 0 ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Row {
                id: pageDotsRow
                objectName: "punchiRadialPageDots"
                Layout.alignment: Qt.AlignHCenter
                visible: root.dotsModel.length > 0
                spacing: 5

                Repeater {
                    model: root.dotsModel
                    delegate: Rectangle {
                        required property var modelData
                        width: modelData.active ? 10 : (modelData.compact ? 4 : 6)
                        height: modelData.compact ? 4 : 6
                        radius: Math.round(height / 2)
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        color: modelData.active
                            ? Kirigami.Theme.highlightColor
                            : Qt.alpha(Kirigami.Theme.textColor, 0.35)

                        Behavior on width {
                            enabled: root.motionEnabled && root.prefs.animatePageTransitions
                            NumberAnimation {
                                duration: RadialMotion.scaledDuration(
                                    RadialMotion.CENTER_TRANSITION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }
    }

    // Keyboard navigation: keep KWin's Tab/Shift+Tab/Escape untouched; support arrows,
    // Return/Enter activation, and non-repeating Delete safe close.
    Keys.onPressed: function(event) {
        if (root.totalCount <= 0)
            return
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
            root.cancelHoverClose()
            root.requestSelection((root.safeCurrentIndex + 1) % root.totalCount, 1)
            event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
            root.cancelHoverClose()
            root.requestSelection((root.safeCurrentIndex - 1 + root.totalCount) % root.totalCount, -1)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.activationRequested(root.safeCurrentIndex)
            event.accepted = true
        } else if (event.key === Qt.Key_Delete) {
            if (!event.isAutoRepeat && root.canClose && root.activePageInfo.localIndex >= 0) {
                const meta = currentLayer.slotMetadata(root.activePageInfo.localIndex)
                root.dispatchSafeClose(root.activePageInfo.localIndex, meta ? meta.windowId : "")
            }
            event.accepted = true
        }
    }
}
