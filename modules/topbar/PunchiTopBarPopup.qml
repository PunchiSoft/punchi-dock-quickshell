// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"
import "../../config/PunchiMotion.js" as PunchiMotion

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
    // Standard minimum clearance between any panel bar/trigger and its balloon
    // tail tip across Menu, Clock Balloon, Calendar, Control Centre, and Tray,
    // matching PunchiTooltipStyle.gap.
    property real anchorGap: Kirigami.Units.largeSpacing
    // Panel surface bottom edge so inset triggers (e.g. Clock Well or tray
    // icons) never pull a popup's tail into or flush against the bar chrome.
    property real minimumAnchorBottomY: 0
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
    property bool keepOpen: false
    property bool escapeOwnedByChild: false
    onKeepOpenChanged: {
        if (!root.keepOpen && root.visible && root.parent && !root.parent.Window.active) {
            root.suppressFocusRestore = true
            root.close()
        }
    }
    property bool revealOnOpen: false
    property bool reducedMotion: false
    property bool openRequested: false
    property real revealProgress: 0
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
            + root.parent.width * 0
            + (root.anchorItem.parent ? root.anchorItem.parent.x * 0 + root.anchorItem.parent.width * 0 : 0)
        : root.screenMargin
    readonly property real anchorRightX: root.anchorItem && root.parent
        ? root.anchorItem.mapToItem(root.parent, root.anchorItem.width, 0).x
            + root.anchorItem.width * 0 + root.anchorItem.x * 0
            + root.parent.width * 0
            + (root.anchorItem.parent ? root.anchorItem.parent.x * 0 + root.anchorItem.parent.width * 0 : 0)
        : root.screenMargin
    readonly property real anchorCenterX: (root.anchorLeftX + root.anchorRightX) / 2
    readonly property real rawAnchorBottomY: root.anchorItem && root.parent
        ? root.anchorItem.mapToItem(root.parent, 0, root.anchorItem.height).y
            + root.anchorItem.y * 0 + root.anchorItem.height * 0
            + root.parent.height * 0
            + (root.anchorItem.parent ? root.anchorItem.parent.y * 0 + root.anchorItem.parent.height * 0 : 0)
        : 0
    readonly property real anchorBottomY: Math.max(root.minimumAnchorBottomY,
        root.rawAnchorBottomY)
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
            root.windowHeight - (root.anchorBottomY + root.anchorGap) - root.screenMargin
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
    // A press on the trigger itself must not close the card: the press would
    // close it and the click that follows would open it again. The trigger's
    // own click toggles it instead. Triggers are panel buttons and tray icons:
    // they report pointerHovered (bar-level hover) or a Control's hovered.
    readonly property var anchorTrigger: root.anchorItem
    readonly property bool anchorUnderPointer: !!root.anchorTrigger && root.anchorTrigger.visible
        && (root.anchorTrigger.pointerHovered === true || root.anchorTrigger.hovered === true)
    closePolicy: (root.escapeOwnedByChild ? 0 : Popup.CloseOnEscape)
        | (root.keepOpen || root.anchorUnderPointer ? 0 : Popup.CloseOnPressOutside)
    parent: null
    width: root.primaryWidth + root.sideExtension
    height: Math.round(Math.min(contentItem.implicitHeight,
        Math.max(0, root.availableBottom - (root.keepBelowAnchor
            ? root.anchorBottomY + root.anchorGap : root.screenMargin))))
    x: root.primaryScreenX - root.primaryOffset
    y: Math.round(root.keepBelowAnchor
        ? root.anchorBottomY + root.anchorGap
        : Math.max(root.screenMargin,
            Math.min(root.availableBottom - root.height,
                root.anchorBottomY + root.anchorGap)))
    onAboutToShow: {
        root.openRequested = true
        root.suppressFocusRestore = false
        if (!root.revealOnOpen) return
        if (root.reducedMotion) root.revealProgress = 1
        else root.revealAnimation.start()
    }
    onAboutToHide: {
        root.openRequested = false
        root.revealAnimation.stop()
    }
    onReducedMotionChanged: {
        if (!root.revealOnOpen || !root.reducedMotion) return
        root.revealAnimation.stop()
        root.revealProgress = root.openRequested ? 1 : 0
    }
    onOpened: Qt.callLater(root.focusFirstIfOpen)
    onClosed: {
        if (root.revealOnOpen) root.revealProgress = 0
        Qt.callLater(function() {
            if (!root || root.openRequested || root.suppressFocusRestore
                    || (root.parent && !root.parent.Window.active)) return
            if (root.anchorItem && root.anchorItem.enabled)
                root.anchorItem.forceActiveFocus(Qt.PopupFocusReason)
        })
    }
    // The standalone entry can settle immediately when reduced motion changes.
    // Qt still owns the popup's window, focus and native close policy.
    readonly property Animation revealAnimation: NumberAnimation {
        target: root
        property: "revealProgress"
        to: 1
        // Use the search island's rebound with a shorter popup duration.
        duration: Kirigami.Units.longDuration * 1.6
        easing.type: PunchiMotion.referenceOutElastic
        easing.amplitude: PunchiMotion.expansionElasticAmplitude
        easing.period: PunchiMotion.expansionElasticPeriod
    }
    Connections {
        // The dock closes its context popup when the host window loses
        // activation. Mirror that native focus signal here; CloseOnPressOutside
        // alone does not cover a click that activates another application.
        target: root.parent ? root.parent.Window.window : null
        function onActiveChanged() {
            if (root.visible && !root.keepOpen && root.parent && !root.parent.Window.active) {
                root.suppressFocusRestore = true
                root.close()
            }
        }
    }
    function focusFirstIfOpen(): void {
        if (!root.openRequested) return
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
        objectName: "topBarPopupContentItem"
        implicitWidth: root.width
        implicitHeight: root.tailHeight + contentColumn.implicitHeight + root.inset * 2
        readonly property real progress: !root.revealOnOpen ? 1
            : root.reducedMotion ? (root.openRequested ? 1 : 0) : root.revealProgress
        enabled: !root.revealOnOpen || root.openRequested
        opacity: Math.max(0, Math.min(1, progress / 0.75))
        transform: [
            Scale {
                origin.x: root.anchorCenterX - root.x
                origin.y: 0
                xScale: 0.90 + 0.10 * surface.progress
                yScale: 0.86 + 0.14 * surface.progress
            },
            Translate {
                y: -14 * (1 - surface.progress)
            }
        ]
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
