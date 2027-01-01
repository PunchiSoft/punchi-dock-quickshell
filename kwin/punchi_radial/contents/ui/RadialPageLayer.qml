// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "RadialGeometry.js" as RadialGeometry
import "RadialMotion.js" as RadialMotion
import "RadialStrings.js" as RadialStrings

// Renders one bounded radial page (at most 10 sectors, independent of total window count).
// Uses DelegateModel.filterOnGroup so a 500-window model instantiates <= 10 sector delegates.
Item {
    id: root
    objectName: "punchiRadialPageLayer"

    property var sourceModel: null
    property int pageStart: 0
    property int pageCount: 0
    property int selectedGlobalIndex: -1
    property int hoveredSlot: -1
    property bool closeReady: false
    property bool canClose: false
    property bool interactive: true
    property bool motionEnabled: true
    property string hoverAnimation: "radialHop"
    property var metrics: RadialGeometry.computeMetrics(1280, 720, Kirigami.Units.gridUnit, "normal")
    property string closeTooltipText: RadialStrings.text("closeWindow", Qt.locale().name)
    property string minimizedTooltipText: RadialStrings.text("minimizedWindow", Qt.locale().name)
    property string decorationClosePath: ""
    property size decorationButtonSize: Qt.size(16, 16)
    // Displayed ring angle in radians. Zero keeps Punchi Radial's fixed layout.
    property real ringRotation: 0
    // Punchi Orbit keeps the selection wedge fixed at twelve o'clock.
    property bool orbitMode: false

    signal closeButtonClicked(int globalIndex, string windowId)

    readonly property int sectorCount: Math.max(0, Math.min(pageCount, 10))
    readonly property int instantiatedCount: sectorRepeater.count
    readonly property real centerX: metrics.center
    readonly property real centerY: metrics.center
    // Metadata map populated by active delegates so slotMetadata() stays strictly typed for qmllint.
    property var slotMetadataMap: ({})

    width: metrics.canvasSide
    height: metrics.canvasSide
    readonly property int selectedLocalSlot: {
        if (selectedGlobalIndex < pageStart)
            return -1
        const local = selectedGlobalIndex - pageStart
        return local >= 0 && local < sectorCount ? local : -1
    }

    function updateSlotMetadata(slotIndex: int, entry: var, expectedGlobalIndex: int): void {
        const next = Object.assign({}, root.slotMetadataMap)
        if (entry === null || entry === undefined) {
            const current = next[slotIndex]
            if (current && current.globalIndex === expectedGlobalIndex)
                delete next[slotIndex]
        } else {
            next[slotIndex] = entry
        }
        root.slotMetadataMap = next
    }

    // Rebuilding the filtered group inside items.changed can re-enter
    // QQuickRepeater while it is still moving delegates. Coalesce changes
    // and always use the latest page after the model finishes the update.
    property bool pageSyncPending: false

    function finishPageSync(): void {
        if (root && root.pageSyncPending)
            root.syncPageGroup()
    }

    function syncPageGroup(): void {
        pageSyncPending = false
        if (pageGroup.count > 0)
            pageGroup.remove(0, pageGroup.count)
        if (!sourceModel || sectorCount <= 0) {
            root.slotMetadataMap = ({})
            return
        }
        const total = delegateModel.items.count
        if (pageStart < 0 || pageStart >= total) {
            root.slotMetadataMap = ({})
            return
        }
        const bounded = Math.min(sectorCount, total - pageStart)
        if (bounded > 0) {
            delegateModel.items.addGroups(pageStart, bounded, ["page"])
            const next = {}
            for (let slot = 0; slot < bounded; ++slot) {
                const entry = delegateModel.items.get(pageStart + slot)
                const row = entry ? entry.model : null
                if (row) {
                    const appName = (typeof row.applicationName === "string" && row.applicationName.trim().length > 0)
                        ? row.applicationName.trim()
                        : ((typeof row.resourceClass === "string" && row.resourceClass.trim().length > 0)
                            ? row.resourceClass.trim() : "")
                    next[slot] = {
                        globalIndex: pageStart + slot,
                        caption: (typeof row.caption === "string") ? row.caption : "",
                        applicationName: appName,
                        minimized: !!row.minimized,
                        closeable: !!row.closeable,
                        windowId: (row.windowId !== undefined && row.windowId !== null) ? String(row.windowId) : ""
                    }
                }
            }
            root.slotMetadataMap = next
        }
    }

    onSourceModelChanged: syncPageGroup()
    onPageStartChanged: syncPageGroup()
    onPageCountChanged: syncPageGroup()

    DelegateModel {
        id: delegateModel
        model: root.sourceModel
        filterOnGroup: "page"
        groups: [
            DelegateModelGroup {
                id: pageGroup
                name: "page"
                includeByDefault: false
            }
        ]
        items.onChanged: {
            root.pageSyncPending = true
            Qt.callLater(root.finishPageSync)
        }

        delegate: Item {
            id: sectorItem
            objectName: "punchiRadialSector-" + slotIndex
            required property var model

            readonly property int globalIndex: DelegateModel.itemsIndex
            // DelegateModel exposes the source index even on filtered pages.
            readonly property int slotIndex: globalIndex - root.pageStart
            readonly property bool isSelected: root.selectedGlobalIndex === globalIndex
            readonly property bool isHovered: root.interactive && root.hoveredSlot === slotIndex
            readonly property var geom: RadialGeometry.sectorGeometry(slotIndex, Math.max(1, root.sectorCount))
            readonly property string safeCaption: (model && typeof model.caption === "string") ? model.caption : ""
            readonly property var safeIcon: (model && model.icon) ? model.icon : "application-x-executable"
            readonly property bool isMinimized: !!(model && model.minimized)
            readonly property bool isCloseable: !!(model && model.closeable)
            readonly property string safeWindowId: (model && model.windowId !== undefined && model.windowId !== null)
                ? String(model.windowId) : ""
            readonly property string safeAppName: (model && typeof model.applicationName === "string"
                    && model.applicationName.trim().length > 0)
                ? model.applicationName.trim()
                : ((model && typeof model.resourceClass === "string"
                        && model.resourceClass.trim().length > 0)
                    ? model.resourceClass.trim() : "")

            function publishMetadata(): void {
                if (!root || slotIndex < 0 || slotIndex >= root.sectorCount)
                    return
                root.updateSlotMetadata(sectorItem.slotIndex, {
                    globalIndex: sectorItem.globalIndex,
                    caption: sectorItem.safeCaption,
                    applicationName: sectorItem.safeAppName,
                    minimized: sectorItem.isMinimized,
                    closeable: sectorItem.isCloseable,
                    windowId: sectorItem.safeWindowId
                }, sectorItem.globalIndex)
            }

            Component.onCompleted: publishMetadata()
            Component.onDestruction: {
                // KWin can destroy the page before its remaining delegates.
                if (root)
                    root.updateSlotMetadata(sectorItem.slotIndex, null, sectorItem.globalIndex)
            }
            onSlotIndexChanged: publishMetadata()
            onGlobalIndexChanged: publishMetadata()
            onSafeCaptionChanged: publishMetadata()
            onSafeAppNameChanged: publishMetadata()
            onIsMinimizedChanged: publishMetadata()
            onIsCloseableChanged: publishMetadata()
            onSafeWindowIdChanged: publishMetadata()

            anchors.fill: parent

            Accessible.role: Accessible.ListItem
            Accessible.name: isMinimized && safeCaption.length > 0
                ? (safeCaption + " (" + root.minimizedTooltipText + ")")
                : safeCaption

            RadialSectorMotion {
                id: motion
                selected: sectorItem.isSelected
                motionEnabled: root.motionEnabled
                animationMode: root.hoverAnimation
                hopDistance: root.metrics.hopDistance
                ux: sectorItem.geom.ux
                uy: sectorItem.geom.uy
            }

            // Upright application icon translated strictly along outward unit vector.
            Item {
                id: iconAnchor
                objectName: "punchiRadialIcon-" + sectorItem.slotIndex
                width: root.metrics.iconSize
                height: root.metrics.iconSize
                x: Math.round(root.centerX + root.metrics.iconRadius * sectorItem.geom.ux - width / 2)
                y: Math.round(root.centerY + root.metrics.iconRadius * sectorItem.geom.uy - height / 2)

                // Hop stays in the rotated layer so it remains radial. Stretch is applied
                // in local axes and then counter-rotated, which keeps it screen-aligned.
                transform: Translate {
                    x: motion.translateX
                    y: motion.translateY
                }

                Item {
                    anchors.fill: parent
                    transform: [
                        Scale {
                            origin.x: iconAnchor.width / 2
                            origin.y: iconAnchor.height / 2
                            xScale: motion.stretchX * motion.itemScale
                            yScale: motion.stretchY * motion.itemScale
                        },
                        Rotation {
                            origin.x: iconAnchor.width / 2
                            origin.y: iconAnchor.height / 2
                            angle: -root.ringRotation * 180 / Math.PI
                        }
                    ]

                Kirigami.Icon {
                    id: iconImage
                    anchors.fill: parent
                    source: sectorItem.safeIcon
                    fallback: "application-x-executable"
                    // Subtle dimming for minimized windows; restored to full strength when selected.
                    opacity: (sectorItem.isMinimized && !sectorItem.isSelected) ? 0.65 : 1.0
                    Accessible.ignored: true
                }

                // Non-color minimized state indicator (high-contrast pill with horizontal bar).
                Rectangle {
                    id: minimizedBadge
                    objectName: "punchiRadialMinimizedBadge-" + sectorItem.slotIndex
                    visible: sectorItem.isMinimized
                    width: Math.max(12, Math.round(iconAnchor.width * 0.34))
                    height: Math.max(8, Math.round(iconAnchor.height * 0.22))
                    radius: Math.round(height / 2)
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    color: Kirigami.Theme.backgroundColor
                    border.width: 1
                    border.color: sectorItem.isSelected
                        ? Kirigami.Theme.highlightColor
                        : Kirigami.Theme.textColor

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(6, Math.round(parent.width * 0.55))
                        height: 2
                        radius: 1
                        color: sectorItem.isSelected
                            ? Kirigami.Theme.highlightColor
                            : Kirigami.Theme.textColor
                    }

                    HoverHandler {
                        id: minimizedBadgeHover
                    }

                    PlasmaComponents3.ToolTip.visible: minimizedBadge.visible && minimizedBadgeHover.hovered
                    PlasmaComponents3.ToolTip.text: root.minimizedTooltipText
                }
                }
            }

            // Contextual close button fixed inside the sector near its outer edge,
            // appearing only after 450 ms continuous hover on a closeable window
            // with a valid identity. Binds the target windowId on press so a
            // replacement between press and release never closes the new window.
            RadialCloseButton {
                id: closeButton
                objectName: "punchiRadialClose-" + sectorItem.slotIndex
                readonly property bool hasValidIdentity: sectorItem.safeWindowId.trim().length > 0
                readonly property bool closeSupported: root.interactive && root.canClose
                    && sectorItem.isCloseable && hasValidIdentity
                property bool pointerGestureActive: false
                property string pressedWindowId: ""
                property int pressedGlobalIndex: -1

                function clearPressedTarget(): void {
                    pointerGestureActive = false
                    pressedWindowId = ""
                    pressedGlobalIndex = -1
                }

                visible: closeSupported && ((sectorItem.isHovered && root.closeReady) || activeFocus)
                enabled: visible
                width: root.metrics.closeSize
                height: root.metrics.closeSize
                x: Math.round(root.centerX + root.metrics.closeRadius * sectorItem.geom.ux - width / 2)
                y: Math.round(root.centerY + root.metrics.closeRadius * sectorItem.geom.uy - height / 2)
                z: 4
                decorationImagePath: root.decorationClosePath
                decorationButtonSize: root.decorationButtonSize
                tooltipText: root.closeTooltipText
                contentAngle: -root.ringRotation * 180 / Math.PI

                onVisibleChanged: if (!visible) clearPressedTarget()
                onPressed: {
                    pointerGestureActive = true
                    pressedWindowId = sectorItem.safeWindowId
                    pressedGlobalIndex = sectorItem.globalIndex
                }
                onCanceled: clearPressedTarget()
                onClicked: {
                    const fromPointer = pointerGestureActive
                    const expectedId = fromPointer ? pressedWindowId : sectorItem.safeWindowId
                    const expectedGlobal = fromPointer ? pressedGlobalIndex : sectorItem.globalIndex
                    clearPressedTarget()
                    if (!root.canClose || !sectorItem.isCloseable || sectorItem.globalIndex < 0)
                        return
                    if (expectedId.trim().length === 0 || sectorItem.safeWindowId.trim().length === 0)
                        return
                    if (sectorItem.globalIndex !== expectedGlobal || sectorItem.safeWindowId !== expectedId)
                        return
                    root.closeButtonClicked(sectorItem.globalIndex, expectedId)
                }
            }
        }
    }

    Item {
        id: shapeRing
        objectName: "punchiRadialShapeRing"
        anchors.fill: parent
        transform: Rotation {
            origin.x: root.metrics.center
            origin.y: root.metrics.center
            angle: root.ringRotation * 180 / Math.PI
        }

        Repeater {
            model: root.sectorCount
            Shape {
                id: sectorArc
                required property int index
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true

                readonly property bool marked: !root.orbitMode && sectorArc.index === root.selectedLocalSlot

                ShapePath {
                    strokeWidth: sectorArc.marked ? 1.5 : 1.0
                    strokeColor: sectorArc.marked
                        ? Kirigami.Theme.highlightColor
                        : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    fillColor: sectorArc.marked
                        ? Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                        : Qt.alpha(Kirigami.Theme.backgroundColor, 0.88)
                    fillRule: ShapePath.OddEvenFill

                    Behavior on fillColor {
                        enabled: root.motionEnabled && !root.orbitMode
                        ColorAnimation {
                            duration: RadialMotion.scaledDuration(
                                RadialMotion.SECTOR_TRANSITION_MS, Kirigami.Units.shortDuration, root.motionEnabled)
                        }
                    }

                    PathSvg {
                        path: RadialGeometry.sectorArcPath(
                            root.centerX, root.centerY,
                            root.metrics.innerRadius, root.metrics.outerRadius,
                            sectorArc.index, Math.max(1, root.sectorCount))
                    }
                }
            }
        }
    }

    Shape {
        id: fixedWedge
        objectName: "punchiRadialFixedWedge"
        visible: root.orbitMode && root.sectorCount > 0
        anchors.fill: parent
        z: 1
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            // Stronger than a stacked 0.28 tint: the rotating sectors stay
            // opaque, so the fixed selector has to cover the slice underneath.
            strokeWidth: 2
            strokeColor: Kirigami.Theme.highlightColor
            fillColor: Qt.alpha(Kirigami.Theme.highlightColor, 0.62)
            fillRule: ShapePath.OddEvenFill
            PathSvg {
                path: RadialGeometry.sectorArcPath(
                    root.centerX, root.centerY,
                    root.metrics.innerRadius, root.metrics.outerRadius,
                    0, Math.max(1, root.sectorCount))
            }
        }
    }

    Item {
        id: iconRing
        objectName: "punchiRadialIconRing"
        anchors.fill: parent
        z: 2
        transform: Rotation {
            origin.x: root.metrics.center
            origin.y: root.metrics.center
            angle: root.ringRotation * 180 / Math.PI
        }

        Repeater {
            id: sectorRepeater
            model: delegateModel
        }
    }

    function slotMetadata(slotIndex: int): var {
        if (slotIndex < 0 || slotIndex >= sectorRepeater.count)
            return null
        const entry = root.slotMetadataMap[slotIndex]
        return entry ? entry : null
    }

    Component.onCompleted: syncPageGroup()
    Component.onDestruction: pageSyncPending = false
}
