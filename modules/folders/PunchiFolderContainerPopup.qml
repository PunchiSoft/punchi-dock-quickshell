// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Punchi.Kde as Native
import "../../config"
import "../../components"

Popup {
    id: root
    property var hostWindow: null
    required property PunchiShellSettings settings
    property var opener: null
    // Folder container currently shown. An empty path asks the native folder
    // model for the standard location of its built-in id: Home or Downloads.
    property string appId: ""
    property var container: null
    property list<string> readyContainerIds: []
    // Clipboard the entry menu writes to. The owner may inject one in tests.
    property var clipboardService: null
    readonly property bool homeContainer: !!container && String(container.id) === "home"
        && String(container.path || "").length === 0
    readonly property url containerLocation: locationFor(container)
    readonly property string containerTitle: container && String(container.title).length > 0
        ? String(container.title) : homeContainer ? qsTr("Home") : qsTr("Downloads")
    function locationFor(entry): url {
        const path = entry && entry.path ? String(entry.path) : ""
        if (path.length > 0) return listing.urlForPath(path)
        return entry && String(entry.id) === "home" ? listing.homeUrl : listing.downloadsUrl
    }
    Connections {
        target: root.settings
        // A changed path re-reads the container so an open popup follows it.
        function onContainersChanged() {
            if (root.appId.length === 0) return
            root.container = root.settings.container(root.appId)
            if (root.visible) navigator.begin()
        }
    }
    property string dockEdge: settings.dockEdge
    readonly property bool vertical: dockEdge !== "bottom"
    // The arc paints no surface, so it is placed from the glyph that faces the
    // panel instead of from the middle of a card.
    readonly property bool fanPresentation: content.viewMode === "fan"
    readonly property alias contents: listing
    readonly property alias controller: navigator
    property alias sourceItem: anchor.sourceItem
    property int openSerial: 0
    property bool preparingToShow: false
    // Reason the popup gives its first row. A pointer click must not paint a
    // keyboard band; Enter on a focused launcher must.
    property int openFocusReason: Qt.MouseFocusReason
    property real hostBaseHeight: hostWindow ? hostWindow.height : 0
    property real capturedBaseY: 0
    parent: hostWindow ? hostWindow.contentItem : null
    popupType: Popup.Item
    focus: true
    modal: false; dim: false
    padding: 0; margins: 0
    background: null
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    // The KDE style fades every popup in from transparent. This surface opens
    // with its KWindowEffects blur region already active over the same
    // rectangle, so a transparent first frame shows a frosted rectangle and
    // no legible entry list or loading state until the fade ends. Present the
    // surface opaquely from the first frame; closing fades before it hides,
    // after the fan has folded when the fan is shown.
    enter: Transition {}
    exit: PunchiFanExitTransition {
        folds: root.fanPresentation && content.motionEnabled && !content.listingBlocked
        foldDuration: content.fanFoldDuration
        fadeShare: 0
    }
    property bool closing: false
    // Container whose dock icon shows as an open folder, until the rows are back in.
    readonly property string openAppId: visible || preparingToShow ? appId : ""
    onAboutToShow: root.closing = false
    onAboutToHide: root.closing = true
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    x: Math.max(0, Math.min((parent ? parent.width : 0) - width,
        dockEdge === "left" ? anchor.anchorGeometry.x + anchor.anchorGeometry.width + Kirigami.Units.smallSpacing
            : dockEdge === "right" ? anchor.anchorGeometry.x - width - Kirigami.Units.smallSpacing
            : root.fanPresentation
                ? anchor.anchorGeometry.x + anchor.anchorGeometry.width / 2
                    - content.fanOriginIconCenterX
                : anchor.anchorGeometry.x + anchor.anchorGeometry.width / 2 - width / 2))
    y: vertical ? Math.max(0, Math.min((parent ? parent.height : 0) - height,
        anchor.anchorGeometry.y + anchor.anchorGeometry.height / 2 - height / 2))
        : Math.max(0, capturedBaseY + (hostWindow ? hostWindow.height - hostBaseHeight : 0)
            - height - Kirigami.Units.smallSpacing)
    Native.FolderContents {
        id: listing
        sortMode: root.container && ["name", "size", "modified", "created", "kind"].indexOf(root.container.sortMode) >= 0
            ? root.container.sortMode : "modified"
        // Home shows the standard KDE/XDG user folders at its root. Navigating
        // into one of them clears the filter through the changed location.
        standardUserDirsOnly: root.homeContainer
        // A configured mode is only a request. Subfolders and skipped roots reload.
        keepRows: !!root.container && listing.location === root.containerLocation
            && root.readyContainerIds.indexOf(root.container.id) >= 0
        // Entries the owner kept out of this container. An empty list shows the
        // folder as it is, so new files appear without another choice.
        hiddenEntries: root.container && Array.isArray(root.container.hiddenEntries)
            ? root.container.hiddenEntries : []
    }
    PunchiFolderNavigationController {
        id: navigator
        contents: listing
        opener: root.opener
        rootLocation: root.containerLocation
        rootTitle: root.containerTitle
        onOpenDispatched: root.dismiss()
        onOperationRejected: console.warn("Punchi Dock Quickshell: folder activation rejected")
    }
    PunchiPopupAnchor {
        id: anchor
        followRenderedIcon: root.visible || root.preparingToShow
    }
    function toggleForItem(item: Item, appId: string, entry: var, fromKeyboard): void {
        if (visible || preparingToShow) { dismiss(); return }
        if (!anchor.captureItem(item, root.containerTitle)) return
        // Callers without a container keep the Downloads fallback.
        root.appId = appId ? appId : ""
        root.container = entry ? entry : null
        root.openFocusReason = fromKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason
        capturedBaseY = anchor.anchorGeometry.y - (hostWindow ? hostWindow.height - hostBaseHeight : 0)
        preparingToShow = true
        const serial = ++openSerial
        navigator.begin()
        Qt.callLater(function() {
            if (serial !== root.openSerial) return
            if (!root.sourceItem || !root.sourceItem.visible) { root.dismiss(); return }
            root.open(); root.preparingToShow = false
        })
    }
    function dismiss(): void { ++openSerial; preparingToShow = false; close(); if (!visible) navigator.finish() }
    onSourceItemChanged: if (!sourceItem && (visible || preparingToShow)) dismiss()
    onOpened: content.requestInitialFocus(root.openFocusReason)
    onClosed: {
        navigator.finish()
        if (sourceItem && sourceItem.visible && sourceItem.enabled)
            sourceItem.forceActiveFocus(Qt.PopupFocusReason)
    }
    Native.PopupBlurController {
        id: blurController
        // Popup.Item shares the dock's native window; hostWindow is the
        // Quickshell PanelWindow wrapper, not a QQuickWindow itself.
        window: root.parent ? root.parent.Window.window : null
        // A floating arc has no surface to blur: the effect would frost the
        // empty rectangle around the rows.
        enabled: root.visible && !root.fanPresentation
        geometry: Qt.rect(root.x, root.y, root.width, root.height)
        tailEdge: root.dockEdge === "left" ? "left" : root.dockEdge === "right" ? "right" : "bottom"
        pointer: Qt.point(content.pointerX, content.pointerY)
        tailExtent: content.tailExtent
        cornerRadius: content.cornerRadius
    }
    Connections {
        target: root.parent ? root.parent.Window.window : null
        function onActiveChanged() {
            if (root.visible && !root.parent.Window.active) root.dismiss()
        }
    }
    contentItem: PunchiFolderContainerContent {
        id: content
        controller: navigator
        // The arc needs a horizontal panel; a vertical one presents Grid without
        // rewriting the container's stored presentation.
        viewMode: root.container ? root.settings.effectiveContainerLayout(root.appId) : "grid"
        popupScale: root.settings.popupScale
        popupIconSize: root.settings.popupIconSize
        popupListIconSize: root.settings.popupListIconSize
        popupFanIconSize: root.settings.popupFanIconSize
        fanRowLimit: root.settings.popupFanRowLimit
        fanRowAngle: root.settings.popupFanRowAngle
        fanSpeedPercent: root.settings.popupFanSpeedPercent
        clipboardService: root.clipboardService
        dockEdge: root.dockEdge
        surfaceVisible: root.visible
        surfaceClosing: root.closing
        browseSubfolders: root.container ? root.settings.containerBrowseSubfolders(root.appId) : true
        maximumWidth: Math.max(1, (root.parent ? root.parent.width : Kirigami.Units.gridUnit * 36) - Kirigami.Units.largeSpacing * 2)
        maximumHeight: Math.max(1, Math.min(
            (root.parent ? root.parent.height : Kirigami.Units.gridUnit * 40)
                * root.settings.popupHeightPercent / 100,
            root.vertical ? (root.parent ? root.parent.height : Kirigami.Units.gridUnit * 30)
                : root.capturedBaseY + (root.hostWindow ? root.hostWindow.height - root.hostBaseHeight : 0)
                    - Kirigami.Units.smallSpacing))
        tailEdge: root.dockEdge === "left" ? "left" : root.dockEdge === "right" ? "right" : "bottom"
        pointerX: anchor.anchorGeometry.x + anchor.anchorGeometry.width / 2 - root.x
        pointerY: anchor.anchorGeometry.y + anchor.anchorGeometry.height / 2 - root.y
        originIconSize: anchor.anchorGeometry.height
        blurAvailable: blurController.available
        reducedMotion: root.settings.effectiveReducedMotion
        textShadow: true
        onCloseRequested: root.dismiss()
    }
}
