// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "../config"

// Shared speech-balloon tooltip backed by PunchiBalloonSurface. When
// `targetItem` is set, the tooltip clamps inside the host window bounds, keeps
// its speech tail aimed at the target center, and flips edges near screen
// boundaries or panel chrome.
ToolTip {
    id: root
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    property Item targetItem: null
    property string tailEdge: "bottom"
    property string preferredEdge: "top"
    property real minimumTopY: Kirigami.Units.smallSpacing
    property real anchorBottomFloorY: 0
    property real edgeMargin: Kirigami.Units.smallSpacing
    property real maximumTextWidth: Kirigami.Units.gridUnit * 20
    property int textFormat: Text.PlainText
    property real pointerX: width / 2
    property real pointerY: height / 2
    property string computedTailEdge: root.tailEdge

    readonly property string effectiveTailEdge: root.targetItem ? root.computedTailEdge : root.tailEdge
    readonly property bool verticalTail: root.effectiveTailEdge === "left" || root.effectiveTailEdge === "right"
    readonly property PunchiTooltipStyle metrics: PunchiTooltipStyle {}
    readonly property real strokeInset: metrics.borderWidth / 2
    readonly property real bodyHeight: root.verticalTail ? height : height - metrics.tailHeight
    readonly property real radius: Math.min(metrics.cornerRadius, bodyHeight / 2, width / 2)

    FontMetrics { id: labelMetrics; font: root.font }

    readonly property Item hostBoundsItem: {
        const anchor = root.targetItem || root.parent
        return anchor && anchor.Window && anchor.Window.contentItem
            ? anchor.Window.contentItem : null
    }
    readonly property real availableTextWidth: {
        const boundsWidth = root.hostBoundsItem && root.hostBoundsItem.width > 0
            ? Math.max(Kirigami.Units.gridUnit * 6,
                root.hostBoundsItem.width - root.edgeMargin * 2 - root.leftPadding - root.rightPadding)
            : root.maximumTextWidth
        return Math.max(1, Math.min(root.maximumTextWidth, boundsWidth))
    }

    readonly property real singleLineWidth: Math.ceil(root.text.split("\n").reduce(
        (width, line) => Math.max(width, labelMetrics.advanceWidth(line)), 0))
    readonly property real clampedTextWidth: Math.min(root.availableTextWidth, root.singleLineWidth)

    implicitWidth: root.clampedTextWidth + leftPadding + rightPadding
    implicitHeight: Math.ceil(contentLabel.implicitHeight) + topPadding + bottomPadding
    topPadding: metrics.padding + (root.effectiveTailEdge === "top" ? metrics.tailHeight : 0)
    bottomPadding: metrics.padding + (root.effectiveTailEdge === "bottom" ? metrics.tailHeight : 0)
    leftPadding: metrics.padding + (root.effectiveTailEdge === "left" ? metrics.tailHeight : 0)
    rightPadding: metrics.padding + (root.effectiveTailEdge === "right" ? metrics.tailHeight : 0)
    delay: Kirigami.Units.toolTipDelay
    timeout: -1
    focus: false
    closePolicy: Popup.NoAutoClose

    function reposition(): void {
        if (!root.targetItem) return
        const boundsItem = root.hostBoundsItem
        if (!boundsItem || boundsItem.width <= 0 || boundsItem.height <= 0) return

        const origin = root.targetItem.mapToItem(boundsItem, 0, 0)
        const anchorCenterX = origin.x + root.targetItem.width / 2
        const topCandidateY = origin.y - root.height - root.metrics.gap
        const effectiveBottomBase = Math.max(origin.y + root.targetItem.height, root.anchorBottomFloorY)
        const bottomCandidateY = effectiveBottomBase + root.metrics.gap
        const minTop = Math.max(root.edgeMargin, root.minimumTopY)
        const maxBottom = boundsItem.height - root.edgeMargin

        let nextTailEdge = root.preferredEdge === "bottom" ? "top" : "bottom"
        let screenY = topCandidateY
        if (root.preferredEdge === "bottom") {
            if (bottomCandidateY + root.height <= maxBottom || topCandidateY < minTop) {
                nextTailEdge = "top"
                screenY = bottomCandidateY
            } else {
                nextTailEdge = "bottom"
                screenY = topCandidateY
            }
        } else {
            if (topCandidateY < minTop && bottomCandidateY + root.height <= maxBottom) {
                nextTailEdge = "top"
                screenY = bottomCandidateY
            } else {
                nextTailEdge = "bottom"
                screenY = topCandidateY
            }
        }
        root.computedTailEdge = nextTailEdge

        const minScreenX = root.edgeMargin
        const maxScreenX = Math.max(minScreenX, boundsItem.width - root.width - root.edgeMargin)
        const screenX = Math.round(Math.max(minScreenX,
            Math.min(maxScreenX, anchorCenterX - root.width / 2)))
        const clampedScreenY = Math.round(Math.max(root.edgeMargin,
            Math.min(Math.max(root.edgeMargin, maxBottom - root.height), screenY)))

        const parentItem = root.parent
        const parentOrigin = !parentItem || parentItem === root.targetItem
            ? origin : parentItem.mapToItem(boundsItem, 0, 0)

        root.x = Math.round(screenX - parentOrigin.x)
        root.y = Math.round(clampedScreenY - parentOrigin.y)
        root.pointerX = anchorCenterX - screenX
        root.pointerY = root.height / 2
    }

    onAboutToShow: root.reposition()
    onOpenedChanged: if (root.opened) root.reposition()
    onWidthChanged: if (root.visible) root.reposition()
    onHeightChanged: if (root.visible) root.reposition()
    onTextChanged: if (root.visible) root.reposition()
    onTargetItemChanged: if (root.visible) root.reposition()
    onVisibleChanged: if (root.visible) Qt.callLater(() => { if (root && root.visible) root.reposition() })

    contentItem: Label {
        id: contentLabel
        width: root.availableWidth
        text: root.text
        font: root.font
        color: root.Kirigami.Theme.textColor
        horizontalAlignment: root.text.includes("\n") ? Text.AlignLeft : Text.AlignHCenter
        wrapMode: root.singleLineWidth > root.availableTextWidth ? Text.WordWrap : Text.NoWrap
        textFormat: root.textFormat
    }

    background: PunchiBalloonSurface {
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        borderWidth: root.metrics.borderWidth
        cornerRadius: root.metrics.cornerRadius
        tailHeight: root.metrics.tailHeight
        tailEdge: root.effectiveTailEdge
        pointerX: root.pointerX
        pointerY: root.pointerY
    }
}
