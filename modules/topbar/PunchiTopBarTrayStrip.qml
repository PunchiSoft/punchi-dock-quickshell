// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiTrayItems.js" as PunchiTrayItems
import "../../config/PunchiTrayAutoHidePolicy.js" as Policy

// Compact passive strip displaying opt-in third-party SNI tray applications
// on the top bar without replacing KDE Plasma's native tray or notifications.
RowLayout {
    id: root
    property var tray: null
    property PunchiTopBarTrayRevealGroup revealGroup: null
    property var trayItemModes: ({})
    property bool autoHideEnabled: false
    // "all" renders all bar-visible items (legacy/off mode);
    // "fixed" renders fixed/critical/pinned/attention items;
    // "expandable" renders automatic active items inside the collapsible group.
    property string filterMode: "all"
    property bool showOverflowButton: true
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property bool motionEnabled: true
    property bool selectionActive: false
    property string activeTrayKey: ""
    property bool overflowOpen: false
    property rect screenGeometry: Qt.rect(0, 0, 0, 0)
    property Item barCoordinateItem: null
    property var pointerOverFn: null
    property real tooltipAnchorFloorY: 0
    property int visibleCount: 0
    property int expandableCount: 0
    property int criticalCount: 0
    property int fixedCount: 0
    readonly property real slotWidth: Math.max(root.iconSize + Kirigami.Units.mediumSpacing * 1.5,
        Kirigami.Units.gridUnit * 1.55) + root.spacing
    property int hiddenCount: 0
    property bool hiddenNeedsAttention: false
    readonly property Item overflowButton: trayOverflowButton

    signal menuRequested(string key)
    signal trayItemRemoved(string key)
    signal closeMenuRequested()
    signal closeOtherPopupsRequested()
    signal overflowToggled()

    objectName: root.filterMode === "expandable"
        ? "topBarThirdPartyTrayExpandableStrip" : "topBarThirdPartyTrayStrip"
    spacing: Kirigami.Units.smallSpacing
    visible: root.visibleCount > 0 || (root.showOverflowButton && root.hiddenCount > 0)

    onTrayItemModesChanged: root.refreshCounts()
    onAutoHideEnabledChanged: root.refreshCounts()
    onFilterModeChanged: root.refreshCounts()
    onTrayChanged: Qt.callLater(root.refreshCounts)

    function refreshCounts(): void {
        let fixed = 0
        let shown = 0
        let expandable = 0
        let critical = 0
        let hidden = 0
        let attention = false
        for (let i = 0; i < itemRepeater.count; ++i) {
            const button = itemRepeater.itemAt(i) as PunchiTrayButton
            if (!button) continue
            if (button.destination === "fixed")
                ++fixed
            if (button.isCritical)
                ++critical
            if (button.destination === "expandable")
                ++expandable
            if (button.visibleInThisStrip) {
                ++shown
            } else if (button.destination === "overflow") {
                ++hidden
                if (button.itemNeedsAttention)
                    attention = true
            }
        }
        root.fixedCount = fixed
        root.visibleCount = shown
        root.expandableCount = expandable
        root.criticalCount = critical
        root.hiddenCount = hidden
        root.hiddenNeedsAttention = attention
    }

    function buttonForKey(key: string): Item {
        let matchedHidden = false
        for (let i = 0; i < itemRepeater.count; ++i) {
            const button = itemRepeater.itemAt(i) as PunchiTrayButton
            if (!button || button.itemKey !== key) continue
            if (button.visibleInThisStrip && button.visible)
                return button
            if (button.destination === "overflow")
                matchedHidden = true
        }
        return matchedHidden && root.showOverflowButton && trayOverflowButton.visible
            ? trayOverflowButton : null
    }

    function globalPoint(item: Item, localX: real, localY: real): point {
        if (root.barCoordinateItem && root.screenGeometry.width > 0) {
            const p = item.mapToItem(root.barCoordinateItem, localX, localY)
            return Qt.point(Math.round(root.screenGeometry.x + p.x),
                Math.round(root.screenGeometry.y + p.y))
        }
        const g = item.mapToGlobal(localX, localY)
        return Qt.point(Math.round(g.x), Math.round(g.y))
    }

    Repeater {
        id: itemRepeater
        model: root.tray ? (root.tray.allItems || root.tray.items) : null
        onItemAdded: root.refreshCounts()
        onItemRemoved: (index, item) => {
            const button = item as PunchiTrayButton
            if (button)
                root.trayItemRemoved(button.itemKey)
            root.refreshCounts()
        }
        delegate: PunchiTrayButton {}
    }

    AbstractButton {
        id: trayOverflowButton
        objectName: root.showOverflowButton
            ? "topBarTrayOverflowButton" : "topBarExpandableTrayOverflowButton"
        visible: root.showOverflowButton && root.hiddenCount > 0
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        padding: Kirigami.Units.smallSpacing
        leftPadding: Kirigami.Units.smallSpacing
        rightPadding: Kirigami.Units.smallSpacing
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        implicitWidth: Math.max(Math.round(root.iconSize * 0.85) + leftPadding + rightPadding,
            Kirigami.Units.gridUnit * 1.35)
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.75,
            root.iconSize + topPadding + bottomPadding)
        Layout.alignment: Qt.AlignVCenter
        readonly property bool pointerHovered: root.pointerOverFn
            ? root.pointerOverFn(trayOverflowButton) : trayOverflowButton.hovered
        readonly property bool hoverEmphasis: trayOverflowButton.pointerHovered && !root.selectionActive
        readonly property bool focusVisible: trayOverflowButton.activeFocus && trayOverflowButton.Window.active
        Accessible.name: qsTr("Hidden tray icons")
        Accessible.role: Accessible.Button
        Accessible.onPressAction: trayOverflowButton.clicked()

        PunchiBalloonTooltip {
            objectName: "topBarTrayOverflowTooltip"
            targetItem: trayOverflowButton
            preferredEdge: "bottom"
            anchorBottomFloorY: root.tooltipAnchorFloorY
            text: qsTr("Hidden tray icons (%1)").arg(root.hiddenCount)
            visible: trayOverflowButton.hoverEmphasis && root.hiddenCount > 0
        }

        PunchiPointerCursor {}

        contentItem: Item {
            implicitWidth: Math.max(12, Math.round(root.iconSize * 0.72))
            implicitHeight: root.iconSize

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Math.max(12, Math.round(root.iconSize * 0.72))
                height: width
                source: root.overflowOpen ? "arrow-up-symbolic" : "arrow-down-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
                Accessible.ignored: true
            }

            Rectangle {
                objectName: root.showOverflowButton
                    ? "topBarTrayOverflowAttentionDot" : "topBarExpandableTrayOverflowAttentionDot"
                visible: root.hiddenNeedsAttention
                anchors.right: parent.right
                anchors.top: parent.top
                width: 6
                height: 6
                radius: width / 2
                color: Kirigami.Theme.highlightColor
            }
        }

        background: Rectangle {
            radius: Kirigami.Units.cornerRadius * 2
            color: trayOverflowButton.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.30)
                : root.overflowOpen ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                : trayOverflowButton.hoverEmphasis ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                : "transparent"
            border.width: trayOverflowButton.focusVisible
                ? Math.max(1, Kirigami.Units.smallSpacing / 4) : 0
            border.color: Kirigami.Theme.highlightColor

            Behavior on color {
                enabled: root.motionEnabled && Kirigami.Units.longDuration > 0
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }

        onClicked: root.overflowToggled()
    }

    component PunchiTrayButton: AbstractButton {
        id: trayButton
        required property var model
        required property string itemKey
        required property string itemId
        required property string title
        required property string toolTipTitle
        required property string toolTipText
        required property string iconSource
        required property string overlayIconSource
        required property bool hasMenu
        required property bool itemIsMenu
        readonly property string itemStatus: model && model.status !== undefined
            ? String(model.status) : "Active"
        readonly property bool itemNeedsAttention: !!(model && model.needsAttention === true)
        readonly property string appKey: PunchiTrayItems.normalizeKey(itemId, title, toolTipTitle)
        readonly property bool isCritical: Policy.isVerifiedCriticalTrayItem(itemId, appKey, itemStatus)
        readonly property string destination: Policy.classifyTrayItem(
            root.trayItemModes,
            {
                itemId: itemId,
                appKey: appKey,
                title: title,
                toolTipTitle: toolTipTitle,
                status: itemStatus,
                needsAttention: itemNeedsAttention
            },
            root.autoHideEnabled)
        readonly property bool visibleInBar: destination === "fixed" || destination === "expandable"
        readonly property bool visibleInThisStrip: root.filterMode === "fixed"
            ? destination === "fixed"
            : (root.filterMode === "expandable" ? destination === "expandable" : visibleInBar)
        visible: visibleInThisStrip
        transform: PunchiTrayItemReveal {
            id: trayReveal
            button: trayButton
            group: trayButton.visible ? root.revealGroup : null
        }
        opacity: trayReveal.progress
        enabled: trayReveal.progress >= 0.85
        onVisibleInThisStripChanged: root.refreshCounts()
        onDestinationChanged: root.refreshCounts()
        onIsCriticalChanged: root.refreshCounts()
        onItemNeedsAttentionChanged: root.refreshCounts()
        // Bind press and release to the same live registration key so a
        // replaced or shifted slot never dispatches to the new occupant.
        property string pressedItemKey: ""
        property bool pressInvalidated: false
        onItemKeyChanged: {
            if (pressedItemKey.length > 0 && pressedItemKey !== itemKey)
                pressInvalidated = true
        }
        onPressed: {
            pressedItemKey = itemKey
            pressInvalidated = false
        }
        onCanceled: {
            pressedItemKey = ""
            pressInvalidated = false
        }
        readonly property bool isBitmapSource: iconSource.startsWith("data:")
            || iconSource.startsWith("file:")
            || iconSource.startsWith("/")
        readonly property bool isOverlayBitmap: overlayIconSource.startsWith("data:")
            || overlayIconSource.startsWith("file:")
            || overlayIconSource.startsWith("/")
        readonly property bool selected: root.activeTrayKey.length > 0
            && root.activeTrayKey === trayButton.itemKey
        readonly property bool pointerHovered: root.pointerOverFn
            ? root.pointerOverFn(trayButton) : trayButton.hovered
        readonly property bool hoverEmphasis: trayButton.pointerHovered && !root.selectionActive
        readonly property bool focusVisible: trayButton.activeFocus && trayButton.Window.active
        readonly property string accessibleLabel: toolTipTitle || title || itemId || qsTr("Tray application")
        readonly property string tooltipLabel: toolTipText || accessibleLabel

        objectName: (root.filterMode === "expandable"
            ? "topBarExpandableTrayItem-" : "topBarTrayItem-") + (trayButton.itemId || trayButton.itemKey)
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        padding: Kirigami.Units.smallSpacing
        leftPadding: Kirigami.Units.mediumSpacing * 0.75
        rightPadding: Kirigami.Units.mediumSpacing * 0.75
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        implicitWidth: root.slotWidth - root.spacing
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 1.75,
            root.iconSize + topPadding + bottomPadding)
        Layout.alignment: Qt.AlignVCenter
        Accessible.name: trayButton.accessibleLabel
        Accessible.role: Accessible.Button
        Accessible.onPressAction: trayButton.clicked()
        PunchiBalloonTooltip {
            objectName: "topBarTrayTooltip"
            targetItem: trayButton
            preferredEdge: "bottom"
            anchorBottomFloorY: root.tooltipAnchorFloorY
            text: trayButton.tooltipLabel
            visible: trayButton.hoverEmphasis && trayButton.tooltipLabel.length > 0
        }

        PunchiPointerCursor {}

        contentItem: Item {
            implicitWidth: root.iconSize
            implicitHeight: root.iconSize

            Image {
                id: pixmapImage
                objectName: "topBarTrayPixmapImage"
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                sourceSize: trayButton.iconSource.startsWith("data:")
                    ? Qt.size(-1, -1) : Qt.size(root.iconSize * 2, root.iconSize * 2)
                cache: !trayButton.iconSource.startsWith("data:")
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: trayButton.isBitmapSource ? trayButton.iconSource : ""
                visible: trayButton.isBitmapSource && (status === Image.Ready || status === Image.Loading)
                Accessible.ignored: true
            }

            Kirigami.Icon {
                objectName: "topBarTrayThemeIcon"
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                source: !trayButton.isBitmapSource && trayButton.iconSource.length > 0
                    ? trayButton.iconSource : "application-x-executable"
                fallback: "application-x-executable"
                isMask: false
                visible: !trayButton.isBitmapSource
                    || pixmapImage.status === Image.Error
                    || pixmapImage.status === Image.Null
                Accessible.ignored: true
            }

            Image {
                objectName: "topBarTrayOverlayPixmap"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.max(8, Math.round(root.iconSize * 0.5))
                height: width
                sourceSize: trayButton.overlayIconSource.startsWith("data:")
                    ? Qt.size(-1, -1) : Qt.size(width * 2, height * 2)
                cache: !trayButton.overlayIconSource.startsWith("data:")
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                source: trayButton.isOverlayBitmap ? trayButton.overlayIconSource : ""
                visible: trayButton.isOverlayBitmap && (status === Image.Ready || status === Image.Loading)
                Accessible.ignored: true
            }

            Kirigami.Icon {
                objectName: "topBarTrayOverlayIcon"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.max(8, Math.round(root.iconSize * 0.5))
                height: width
                source: !trayButton.isOverlayBitmap ? trayButton.overlayIconSource : ""
                visible: !trayButton.isOverlayBitmap && trayButton.overlayIconSource.length > 0
                isMask: false
                Accessible.ignored: true
            }
        }

        background: Rectangle {
            objectName: "topBarTrayItemBackground"
            radius: Kirigami.Units.cornerRadius * 2
            color: trayButton.pressed ? Qt.alpha(Kirigami.Theme.highlightColor, 0.30)
                : trayButton.selected ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                : trayButton.hoverEmphasis ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                : "transparent"
            border.width: trayButton.focusVisible
                ? Math.max(1, Kirigami.Units.smallSpacing / 4) : 0
            border.color: Kirigami.Theme.highlightColor

            Behavior on color {
                enabled: root.motionEnabled && Kirigami.Units.longDuration > 0
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }

        TapHandler {
            id: secondaryTap
            acceptedButtons: Qt.RightButton | Qt.MiddleButton
            property string pressedKey: ""
            onActiveChanged: {
                if (active)
                    pressedKey = trayButton.itemKey
            }
            onTapped: function(eventPoint, button) {
                const expectedKey = pressedKey
                pressedKey = ""
                if (!root.tray) return
                if (expectedKey.length > 0 && expectedKey !== trayButton.itemKey)
                    return
                const pt = root.globalPoint(trayButton, eventPoint.position.x, eventPoint.position.y)
                if (button === Qt.MiddleButton) {
                    root.closeOtherPopupsRequested()
                    root.tray.secondaryActivate(trayButton.itemKey, pt.x, pt.y)
                    return
                }
                if (trayButton.selected) {
                    root.closeMenuRequested()
                    return
                }
                if (trayButton.hasMenu) {
                    root.menuRequested(trayButton.itemKey)
                } else {
                    root.closeOtherPopupsRequested()
                    root.tray.contextMenu(trayButton.itemKey, pt.x, pt.y)
                }
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                if (!root.tray) return
                if (event.angleDelta.y !== 0)
                    root.tray.scroll(trayButton.itemKey, event.angleDelta.y, false)
                else if (event.angleDelta.x !== 0)
                    root.tray.scroll(trayButton.itemKey, event.angleDelta.x, true)
            }
        }

        onClicked: {
            const expectedKey = trayButton.pressedItemKey
            const invalidated = trayButton.pressInvalidated
            trayButton.pressedItemKey = ""
            trayButton.pressInvalidated = false
            if (!root.tray) return
            if (invalidated || (expectedKey.length > 0 && expectedKey !== trayButton.itemKey))
                return
            if (trayButton.selected) {
                root.closeMenuRequested()
                return
            }
            if (trayButton.itemIsMenu && trayButton.hasMenu) {
                root.menuRequested(trayButton.itemKey)
                return
            }
            root.closeOtherPopupsRequested()
            const pt = root.globalPoint(trayButton, trayButton.width / 2, trayButton.height / 2)
            root.tray.activate(trayButton.itemKey, pt.x, pt.y)
        }
    }
}
