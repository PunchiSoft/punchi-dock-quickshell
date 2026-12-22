// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Punchi.Kde as Native
import "../config"

ToolButton {
    id: root

    required property string title
    required property string iconName
    // Optional bitmap fallback (e.g. image://punchi-app-icon/...) used when
    // no theme or desktop icon exists; falls back to Kirigami.Icon on error.
    property string iconSource: ""
    property string appId: ""
    property string dockEdge: "bottom"
    readonly property bool vertical: dockEdge === "left" || dockEdge === "right"
    readonly property real inwardDirection: dockEdge === "left" ? 1 : -1
    property real axisOffset: 0
    property bool running: false
    // A container whose popup is showing. Only folder glyphs have an open form;
    // an icon the owner chose from elsewhere stays as it is.
    property bool containerOpen: false
    readonly property string shownIconName: containerOpen
        && /^(folder|user-home)(-|$)/.test(iconName) ? "folder-open" : iconName
    property int updateCount: 0
    property int updateSecurityCount: 0
    property bool updateApplying: false
    property bool tooltipsEnabled: true
    // File drag: the item under the dragged file, or an item that cannot take it.
    property bool dropTarget: false
    property bool dropRejected: false
    readonly property PunchiDockMetrics metrics: PunchiDockMetrics {}
    property int itemSize: metrics.itemSize
    property int iconSize: metrics.iconSize
    property real maximumIconScale: 2
    readonly property int highQualityIconSize: {
        if (!magnificationEnabled) return iconSize
        const targetSize = Math.ceil(iconSize * Math.max(1, maximumIconScale))
        if (targetSize <= iconSize) return iconSize
        if (targetSize <= 64 && iconSize < 64) return 64
        if (targetSize <= 96) return 96
        if (targetSize <= 128) return 128
        if (targetSize <= 256) return 256
        return Math.min(512, targetSize)
    }
    property real targetIconScale: 1
    // 0 keeps the icon fully visible; 1 fully yields it to the window preview.
    property real previewFade: 0
    property bool reducedMotion: false
    property int clickDuration: Kirigami.Units.longDuration
    // The row index and the minimize transition shared by the whole dock.
    property int itemIndex: -1
    property string minimizeMode: "none"
    property int minimizeTargetIndex: -1
    property int minimizeRevision: 0
    readonly property bool feedbackRunning: feedback.running
    readonly property real clickOffsetY: feedback.verticalOffset
    signal activated()
    signal pointerPressed()
    onPressed: if (focusReason === Qt.MouseFocusReason) root.pointerPressed()
    onFocusReasonChanged: if (pressed && focusReason === Qt.MouseFocusReason) root.pointerPressed()
    property bool magnificationEnabled: true
    readonly property real visualIconScale: magnificationEnabled ? targetIconScale : 1
    property real iconOffsetX: (vertical
        ? inwardDirection * (iconSize * 0.5 * (visualIconScale - 1) - clickOffsetY) : axisOffset)
        + reaction.horizontalOffset
    readonly property real iconOffsetY: (vertical ? axisOffset
        : -iconSize * 0.5 * (visualIconScale - 1) + clickOffsetY) + reaction.verticalOffset
    // Parent coordinates, shared by unscaled surfaces attached to the icon.
    readonly property point iconTopCenter: Qt.point(
        root.x + root.width / 2 + root.iconOffsetX,
        root.y + root.height / 2 + root.iconOffsetY - root.iconSize * root.visualIconScale / 2)

    readonly property real highlightInset: Kirigami.Units.smallSpacing
    containmentMask: QtObject {
        function contains(position: point): bool {
            const halfWidth = root.width / 2 - root.highlightInset
            const halfHeight = root.height / 2 - root.highlightInset
            return Math.abs(position.x - root.width / 2) <= halfWidth
                && Math.abs(position.y - root.height / 2) <= halfHeight
        }
    }

    scale: visualIconScale
    opacity: dropRejected ? 0.4 : 1
    Behavior on opacity { enabled: !root.reducedMotion; NumberAnimation { duration: Kirigami.Units.shortDuration } }
    transform: Translate {
        x: root.iconOffsetX
        y: root.iconOffsetY
    }

    implicitWidth: itemSize
    implicitHeight: itemSize
    text: title
    display: AbstractButton.IconOnly
    icon.name: iconName
    icon.width: iconSize
    icon.height: iconSize
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: title
    Accessible.description: {
        const parts = []
        if (root.running) parts.push(qsTr("Running"))
        if (root.updateApplying) parts.push(qsTr("Installing updates"))
        else if (root.updateCount > 0) parts.push(root.updateSecurityCount > 0
            ? (root.updateCount === 1 ? qsTr("1 security update available")
                : qsTr("%n security updates available", "", root.updateCount))
            : (root.updateCount === 1 ? qsTr("1 update available")
                : qsTr("%n updates available", "", root.updateCount)))
        return parts.join(". ")
    }
    onClicked: {
        feedback.play()
        root.activated()
    }
    onEnabledChanged: if (!enabled) feedback.reset()
    onVisibleChanged: if (!visible) feedback.reset()
    Accessible.onPressAction: root.clicked()

    PunchiDockClickFeedback {
        id: feedback
        iconSize: root.iconSize
        duration: root.clickDuration
        motionEnabled: !root.reducedMotion && root.enabled && root.visible
    }

    PunchiDockMinimizeReaction {
        id: reaction
        mode: root.minimizeMode
        itemIndex: root.itemIndex
        targetIndex: root.minimizeTargetIndex
        revision: root.minimizeRevision
        iconSize: root.iconSize
        vertical: root.vertical
        bounceDirection: root.dockEdge === "bottom" || root.dockEdge === "right" ? -1 : 1
        motionEnabled: !root.reducedMotion && root.enabled && root.visible
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()

    // Keep a fixed high-resolution source and animate only scene transforms.
    contentItem: Item {
        opacity: 1 - root.previewFade
        scale: 1 - root.previewFade * 0.12
        Image {
            id: bitmapIcon
            objectName: "launcher-bitmap-icon"
            anchors.centerIn: parent
            width: root.highQualityIconSize
            height: width
            source: root.iconSource
            fillMode: Image.PreserveAspectFit
            smooth: true
            cache: true
            asynchronous: false
            scale: root.iconSize / root.highQualityIconSize
            visible: root.iconSource.length > 0
                && status !== Image.Error && status !== Image.Null
            Accessible.ignored: true
        }
        Kirigami.Icon {
            Native.IconThemeRefresh.enabled: true
            objectName: "launcher-theme-icon"
            anchors.centerIn: parent
            width: root.highQualityIconSize
            height: width
            source: root.shownIconName
            visible: !bitmapIcon.visible
            roundToIconSize: false
            smooth: true
            scale: root.iconSize / root.highQualityIconSize
            Accessible.ignored: true
        }
    }


    background: PunchiDockHighlight {
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: root.iconSize + root.metrics.borderWidth * 2
        height: width
        resolutionScale: root.visualIconScale
        hovered: root.hovered || root.dropTarget
        focused: root.visualFocus || root.dropTarget
        pressed: root.down
        highlightColor: root.palette.highlight
        strokeWidth: root.metrics.borderWidth
    }
    // The outline is above the icon; the translucent hover fill stays below it.
    PunchiDockHighlight {
        objectName: "launcher-focus-outline"
        x: root.background.x
        y: root.background.y
        width: root.background.width
        height: root.background.height
        z: 1
        visible: root.visualFocus
        outlineOnly: true
        focused: root.visualFocus
        highlightColor: root.palette.highlight
        strokeWidth: root.metrics.borderWidth
        resolutionScale: root.visualIconScale
    }

    PunchiDockTooltip {
        id: balloon
        objectName: "launcher-tooltip"
        parent: root.parent
        text: root.title
        font: root.font
        palette: root.palette
        visible: root.tooltipsEnabled && root.hovered && root.enabled
        tailEdge: root.dockEdge === "left" ? "left" : root.dockEdge === "right" ? "right" : "bottom"
        x: root.dockEdge === "left" ? root.iconTopCenter.x + root.iconSize * root.visualIconScale / 2 + metrics.gap
            : root.dockEdge === "right" ? root.iconTopCenter.x - root.iconSize * root.visualIconScale / 2 - width - metrics.gap
            : root.iconTopCenter.x - width / 2
        y: root.vertical ? root.iconTopCenter.y + root.iconSize * root.visualIconScale / 2 - height / 2
            : root.iconTopCenter.y - height - metrics.gap
    }
    // Child of the tile: the existing magnification scale and translate carry the
    // badge with the icon, so it can never lag behind the wave.
    PunchiUpdateBadge {
        count: root.updateCount
        securityCount: root.updateSecurityCount
        applying: root.updateApplying
        baseSize: root.metrics.badgeBaseSize
        baseFontPixelSize: root.metrics.badgeFontPixelSize
        maximumScale: root.maximumIconScale
        motionEnabled: !root.reducedMotion && root.visible && root.enabled
        // Lower-right icon corner, in tile coordinates, with a small overlap:
        // the corner KDE gives its update notification dots, clear of the
        // upper-right area reserved for the window controls.
        anchorX: root.width / 2 + root.iconSize / 2 - root.metrics.badgeInset
        anchorY: root.height / 2 + root.iconSize / 2 - root.metrics.badgeInset
        z: 2
        objectName: "launcher-update-badge-" + root.appId
    }
    Rectangle {
        id: runningDot
        objectName: "launcher-running-marker-" + root.appId
        parent: root.parent
        visible: root.running && root.visible
        width: root.metrics.runningMarkerSize
        height: width
        radius: width / 2
        antialiasing: true
        color: root.palette.windowText
        opacity: 0.75
        x: root.x + root.width / 2 + root.iconOffsetX - width / 2
        y: root.vertical ? root.iconTopCenter.y + root.iconSize * root.visualIconScale
            + (root.metrics.bottomContentPadding - height) / 2
            : root.y + root.height + (root.metrics.bottomContentPadding - height) / 2
        Accessible.ignored: true
    }
}
