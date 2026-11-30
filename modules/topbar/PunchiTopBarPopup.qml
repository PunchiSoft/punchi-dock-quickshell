// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Shared popup policy of the top panel: one rounded card with an upward tail
// anchored to the trigger, clamped to the window it lives in, closable with
// Escape or an outside click, and restoring the trigger's focus on close.
Popup {
    id: root
    property Item anchorItem: null
    // "right" pins the popup to the window's right margin, like a control
    // centre opening toward the screen edge; "left" pins it to its trigger.
    property string alignment: "center"
    property real preferredWidth: Kirigami.Units.gridUnit * 13
    property real sideExtension: 0
    property bool extendLeft: false
    property real primaryContentHeight: contentColumn.implicitHeight
    property real inset: Kirigami.Units.largeSpacing
    property real tailHeight: Kirigami.Units.largeSpacing
    // Optional bounds for a card that must stay inside the usable screen area
    // (the quick controls). The defaults reproduce the previous window bounds
    // for the shared menu and calendar popups.
    property real availableLeft: root.screenMargin
    property real availableRight: root.windowWidth - root.screenMargin
    property real availableBottom: root.windowHeight - root.screenMargin
    // The quick controls replace the shared card-height formula; a negative
    // value keeps the menu/calendar default, including its historic floor.
    property real contentMaximumHeight: -1
    property real minimumContentHeight: Kirigami.Units.gridUnit * 4
    // The quick controls never slide above the trigger when the usable height
    // is smaller than the card chrome. The menu and calendar keep the historic
    // centred/clamped placement.
    property bool keepBelowAnchor: false
    readonly property real boundsWidth: Math.max(0,
        root.availableRight - root.availableLeft)
    // Set only by a sibling popup that replaces this one; the old card must
    // not pull focus away from the newly opened card.
    property bool suppressFocusRestore: false
    // The panel window owns the screen geometry; clamp against it, never the
    // bar, so a tall card can use the space under the bar.
    readonly property real screenMargin: Kirigami.Units.smallSpacing
    readonly property real windowWidth: root.parent ? root.parent.width : root.preferredWidth
    readonly property real windowHeight: root.parent ? root.parent.height : 0
    // The trigger is laid out after this popup is created. Reading its x/width
    // (times zero) keeps the binding dependent on the layout result; mapToItem
    // alone is a function call QML cannot track, which left the card at the
    // screen edge before the first layout.
    readonly property real anchorLeftX: root.anchorItem && root.parent
        ? root.anchorItem.mapToItem(root.parent, 0, 0).x + root.anchorItem.x * 0
        : root.screenMargin
    readonly property real anchorRightX: root.anchorItem && root.parent
        ? root.anchorItem.mapToItem(root.parent, root.anchorItem.width, 0).x
            + root.anchorItem.width * 0 + root.anchorItem.x * 0
        : root.screenMargin
    readonly property real anchorCenterX: (root.anchorLeftX + root.anchorRightX) / 2
    readonly property real anchorBottomY: root.anchorItem && root.parent
        ? root.anchorItem.mapToItem(root.parent, 0, root.anchorItem.height).y
            + root.anchorItem.y * 0 + root.anchorItem.height * 0
        : 0
    readonly property int primaryWidth: Math.round(Math.min(root.preferredWidth,
        root.boundsWidth))
    readonly property real primaryOffset: root.extendLeft ? root.sideExtension : 0
    readonly property real primaryHeight: Math.min(root.height,
        root.tailHeight + root.primaryContentHeight + root.inset * 2)
    readonly property real desiredX: root.alignment === "right"
        ? root.availableRight - root.primaryWidth
        : root.alignment === "left" ? root.anchorLeftX
        : root.anchorCenterX - root.primaryWidth / 2
    readonly property int primaryScreenX: Math.round(Math.max(root.availableLeft,
        Math.min(root.availableRight - root.primaryWidth, root.desiredX)))
    // Space a content card may use inside this popup. A card that can overflow
    // reads it and scrolls instead of growing past the screen edge.
    readonly property real maximumContentHeight: root.contentMaximumHeight >= 0
        ? root.contentMaximumHeight
        : Math.max(root.minimumContentHeight,
            root.windowHeight - root.anchorBottomY - root.screenMargin * 2
                - root.tailHeight - root.inset * 2)
    readonly property real pointerX: Math.max(Kirigami.Units.gridUnit,
        Math.min(root.primaryWidth - Kirigami.Units.gridUnit, root.anchorCenterX - root.primaryScreenX))
    default property alias popupContent: contentColumn.data
    objectName: "topBarPopup"
    modal: false
    dim: false
    focus: true
    padding: 0
    // The style background is a rectangle and would cover the shared balloon.
    background: null
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    parent: null
    width: root.primaryWidth + root.sideExtension
    height: Math.round(Math.min(contentItem.implicitHeight,
        Math.max(0, root.availableBottom - (root.keepBelowAnchor
            ? root.anchorBottomY + Kirigami.Units.smallSpacing : root.screenMargin))))
    x: root.primaryScreenX - root.primaryOffset
    y: Math.round(root.keepBelowAnchor
        ? root.anchorBottomY + Kirigami.Units.smallSpacing
        : Math.max(root.screenMargin,
            Math.min(root.availableBottom - root.height,
                root.anchorBottomY + Kirigami.Units.smallSpacing)))
    onOpened: Qt.callLater(root.focusFirst)
    onClosed: Qt.callLater(function() {
        if (root.suppressFocusRestore) {
            root.suppressFocusRestore = false
            return
        }
        if (root.anchorItem && root.anchorItem.enabled)
            root.anchorItem.forceActiveFocus(Qt.PopupFocusReason)
    })
    Connections {
        // The dock closes its context popup when the host window loses
        // activation. Mirror that native focus signal here; CloseOnPressOutside
        // alone does not cover a click that activates another application.
        target: root.parent ? root.parent.Window.window : null
        function onActiveChanged() {
            if (root.visible && root.parent && !root.parent.Window.active)
                root.close()
        }
    }
    function focusFirst(): void {
        const items = contentColumn.children
        for (let index = 0; index < items.length; ++index) {
            const item = items[index]
            if (item && typeof item.focusFirst === "function") {
                item.focusFirst()
                return
            }
        }
    }
    contentItem: Item {
        id: surface
        implicitWidth: root.width
        implicitHeight: root.tailHeight + contentColumn.implicitHeight + root.inset * 2
        PunchiBalloonSurface {
            objectName: "topBarPopupSurface"
            x: root.primaryOffset
            width: root.primaryWidth
            height: root.primaryHeight
            tailEdge: "top"
            tailHeight: root.tailHeight
            pointerX: root.pointerX
            cornerRadius: Kirigami.Units.cornerRadius * 2
        }
        ColumnLayout {
            id: contentColumn
            objectName: "topBarPopupContent"
            x: root.inset
            y: root.tailHeight + root.inset
            width: surface.width - root.inset * 2
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
