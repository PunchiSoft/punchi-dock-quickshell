// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Punchi.Kde as Native
import "../../config"
import "../../services"
import "../../adapters/kde"
import "../folders"
import "../recent"

PanelWindow {
    id: root
    readonly property ShellScreen panelScreen: root.screen
    required property PunchiDockServices services
    readonly property PunchiShellSettings settings: root.services.settings
    readonly property PunchiShellSettings preferences: root.settings
    readonly property var recentApplications: root.services.recentApplications
    readonly property var updateNotice: root.services.updateNotice
    // Placement policy is injected by the host. A standalone dock (tests) keeps
    // the previous unconditional behavior.
    property var screenPolicy: null
    property var desktopPolicy: null
    property bool requestedVisible: true
    // Height reserved by the top panel. Wayland never tells a surface where it
    // is, and a side dock starts below that panel.
    property real topReserve: 0
    // The fullscreen menu names the screen it owns; the shell binds the
    // visibility hold (`menuOpen`) and whether the menu surface is still mapped
    // (`menuMapped`, which includes the closing fade).
    property bool menuOpen: false
    property bool menuMapped: false
    // The menu uses the Top layer for the top-bar-over-menu combination while
    // the dock is intentionally not over the menu. Keep the dock's reservation
    // but remove its visual and input surface for the whole mapped lifetime.
    property bool menuCovered: false
    readonly property bool screenAllowed: screenPolicy && root.panelScreen
        ? screenPolicy.allows(root.panelScreen) : true
    readonly property bool desktopAllowed: desktopPolicy ? desktopPolicy.desktopAllowed : true
    readonly property bool activityAllowed: desktopPolicy ? desktopPolicy.activityAllowed : true
    readonly property bool policyAllowed: desktopPolicy ? desktopPolicy.allowed : true
    readonly property bool windowAllowed: requestedVisible && screenAllowed && policyAllowed
    property bool configuring: false
    PunchiDockConfigurationController { hostWindow: root; active: root.configuring
        visibilityProperty: "requestedVisible" }
    signal settingsRequested()
    // The dock owns the click; the shell decides which surface answers it.
    signal menuRequested(string screenKey)
    // A dock action ran while the fullscreen menu was open; the shell closes it.
    signal menuDismissRequested()
    signal applicationLaunchFinished(string desktopId, bool success, string error)

    // The user-close action unmaps the window. Placement policy keeps the
    // surface mapped and opaque-free, so Quickshell never sees the last
    // window close while a desktop or screen is excluded.
    visible: root.requestedVisible

    readonly property bool vertical: root.settings.dockEdge === "left" || root.settings.dockEdge === "right"
    readonly property real baseLength: view.itemCount * root.settings.itemSize
        + Math.max(0, view.itemCount - 1) * root.settings.spacing + root.settings.padding * 2
    readonly property real edgeClearance: visibilityController.edgeMode ? root.settings.effectiveEdgeMargin : 0
    Connections {
        target: root.settings
        function onDockEdgeChanged() {
            if (root.contextMenu) root.contextMenu.dismiss()
            if (root.folderPopup) root.folderPopup.dismiss()
            if (root.recentPopup) root.recentPopup.dismiss()
            view.resetPreview()
            visibilityController.reveal()
        }
    }
    // Coexist with Plasma and respect its reserved screen space.
    anchors.bottom: root.windowAllowed
    anchors.top: root.vertical && root.windowAllowed
    anchors.left: root.windowAllowed && root.settings.dockEdge === "left"
    anchors.right: root.windowAllowed && root.settings.dockEdge === "right"
    exclusiveZone: root.windowAllowed ? panelPolicy.exclusiveZone : 0
    exclusionMode: !root.windowAllowed || visibilityController.edgeMode
        ? ExclusionMode.Ignore : ExclusionMode.Normal
    // Bind the typed value when a panel exists. Offscreen Quickshell parses
    // this component without its platform implementation of PanelWindow.
    property margins dockMargins
    dockMargins.bottom: !root.vertical && !visibilityController.edgeMode ? root.settings.effectiveEdgeMargin : 0
    dockMargins.left: root.settings.dockEdge === "left" && !visibilityController.edgeMode ? root.settings.effectiveEdgeMargin : 0
    dockMargins.right: root.settings.dockEdge === "right" && !visibilityController.edgeMode ? root.settings.effectiveEdgeMargin : 0
    Binding {
        target: root
        property: "margins"
        value: root.dockMargins
    }
    implicitWidth: root.windowAllowed
        ? (root.panelScreen ? root.panelScreen.width : view.implicitWidth) : 1
    readonly property real dockAllocationHeight: (root.vertical ? view.implicitWidth : view.implicitHeight)
        + root.edgeClearance
    readonly property real slideDistance: slideGeometry.distance
    PunchiDockSlideGeometry { id: slideGeometry }
    // Opposite main-axis anchors let KWin supply the usable vertical extent.
    // The visible dock stays compact and centered inside this masked allocation.
    implicitHeight: !root.windowAllowed ? 1
        : root.vertical && root.panelScreen ? root.panelScreen.height : windowGeometry.windowHeight
    color: "transparent"
    // Stable transparent allocation must not intercept input in the surrounding desktop.
    mask: Region {
        Region {
            x: root.windowAllowed ? Math.floor(inputArea.x) : 0
            y: root.windowAllowed ? Math.floor(inputArea.y) : 0
            width: root.windowAllowed && !root.menuCovered ? Math.ceil(inputArea.width) : 0
            height: root.windowAllowed && !root.menuCovered ? Math.ceil(inputArea.height) : 0
        }
        Region {
            x: edgeDrop.enabled ? Math.floor(edgeDrop.x) : 0
            y: edgeDrop.enabled ? Math.floor(edgeDrop.y) : 0
            width: edgeDrop.enabled ? Math.ceil(edgeDrop.width) : 0
            height: edgeDrop.enabled ? Math.ceil(edgeDrop.height) : 0
        }
        Region {
            x: root.windowAllowed && !root.menuCovered && view.previewIndex >= 0
                ? Math.floor((root.width - view.restingWidth) / 2
                    + view.previewInputFrame.x - view.previewFinalLeftExtra) : 0
            y: root.windowAllowed && !root.menuCovered && view.previewIndex >= 0
                ? Math.floor(view.y + view.previewInputFrame.y) : 0
            width: root.windowAllowed && !root.menuCovered && view.previewIndex >= 0
                ? Math.ceil(view.previewInputFrame.width) : 0
            height: root.windowAllowed && !root.menuCovered && view.previewIndex >= 0
                ? Math.ceil(view.previewInputFrame.height) : 0
        }
        Region {
            x: root.windowAllowed && !root.menuCovered && root.contextMenu ? Math.floor(root.contextMenu.x) : 0
            y: root.windowAllowed && !root.menuCovered && root.contextMenu ? Math.floor(root.contextMenu.y) : 0
            width: root.windowAllowed && !root.menuCovered && root.contextMenu && root.contextMenu.visible ? Math.ceil(root.contextMenu.width) : 0
            height: root.windowAllowed && !root.menuCovered && root.contextMenu && root.contextMenu.visible ? Math.ceil(root.contextMenu.height) : 0
        }
        Region {
            x: root.windowAllowed && !root.menuCovered && root.folderPopup ? Math.floor(root.folderPopup.x) : 0
            y: root.windowAllowed && !root.menuCovered && root.folderPopup ? Math.floor(root.folderPopup.y) : 0
            width: root.windowAllowed && !root.menuCovered && root.folderPopup && root.folderPopup.visible ? Math.ceil(root.folderPopup.width) : 0
            height: root.windowAllowed && !root.menuCovered && root.folderPopup && root.folderPopup.visible ? Math.ceil(root.folderPopup.height) : 0
        }
        Region {
            x: root.windowAllowed && !root.menuCovered && root.recentPopup ? Math.floor(root.recentPopup.x) : 0
            y: root.windowAllowed && !root.menuCovered && root.recentPopup ? Math.floor(root.recentPopup.y) : 0
            width: root.windowAllowed && !root.menuCovered && root.recentPopup && root.recentPopup.visible ? Math.ceil(root.recentPopup.width) : 0
            height: root.windowAllowed && !root.menuCovered && root.recentPopup && root.recentPopup.visible ? Math.ceil(root.recentPopup.height) : 0
        }
    }
    onVisibleChanged: if (!visible) { if (root.contextMenu) root.contextMenu.dismiss(); if (root.folderPopup) root.folderPopup.dismiss(); if (root.recentPopup) root.recentPopup.dismiss(); trash.cancel() }
    onMenuCoveredChanged: if (root.menuCovered) {
        if (root.contextMenu) root.contextMenu.dismiss()
        if (root.folderPopup) root.folderPopup.dismiss()
        if (root.recentPopup) root.recentPopup.dismiss()
        trash.cancel()
    }
    onWindowAllowedChanged: if (!root.windowAllowed) {
        if (root.contextMenu) root.contextMenu.dismiss()
        if (root.folderPopup) root.folderPopup.dismiss()
        if (root.recentPopup) root.recentPopup.dismiss()
        trash.cancel()
    }
    // The fullscreen menu yields the overlay layer while its surface is mapped,
    // so the dock keeps its place in front of the menu instead of disappearing
    // behind it, including while the menu's closing fade runs.
    WlrLayershell.layer: root.menuMapped ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "dock"
    WlrLayershell.keyboardFocus: dockFocusPolicy.acceptsKeyboard
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    PunchiDockFocusPolicy {
        id: dockFocusPolicy
        surfaceVisible: visibilityController.surfaceVisible && root.windowAllowed
            && !root.menuCovered
        menuOpen: view.contextMenuOpen || (root.recentPopup ? root.recentPopup.visible || root.recentPopup.preparingToShow : false)
        keyboardNavigationRequested: view.keyboardNavigationRequested
    }

    PunchiDockWindowGeometry {
        id: windowGeometry
        baseHeight: root.dockAllocationHeight
        screenHeight: root.panelScreen ? (root.vertical ? root.panelScreen.width : root.panelScreen.height) : 0
        bottomMargin: visibilityController.edgeMode ? 0 : root.settings.effectiveEdgeMargin
        edgeHeight: root.settings.metrics.borderWidth
        surfaceVisible: visibilityController.surfaceVisible && root.windowAllowed
            && !root.menuCovered
    }
    PunchiDockVisibilityController {
        id: visibilityController
        autoHide: panelPolicy.effectiveMode === "autohide"
        dodgeWindows: panelPolicy.effectiveMode === "dodge-windows"
        overlapAvailable: overlap.available
        overlapping: overlap.overlapping
        showingDesktop: overlap.showingDesktop
        configuring: root.configuring
        pointerInside: inputArea.hovered || nativeEdge.pointerInside || view.previewHovered
            || view.fileDragActive || edgeDrop.containsDrag
        menuOpen: root.menuOpen || view.contextMenuOpen
            || (root.folderPopup ? root.folderPopup.visible || root.folderPopup.preparingToShow : false)
            || (root.recentPopup ? root.recentPopup.visible || root.recentPopup.preparingToShow : false)
            || trashConfirmation.visible || trash.confirming || root.services.trashState.busy
        previewOpen: view.previewOpen
        keyboardFocused: visibilityController.surfaceVisible && view.keyboardFocused && view.Window.active
        reducedMotion: root.settings.effectiveReducedMotion
        transitionDuration: root.settings.slideDuration
        // Capture on the unbounded progress so an entry settle is not mistaken
        // for a settled endpoint and the travel stays frozen during reversal.
        onHiding: slideGeometry.capture(visibilityController.slideProgress,
            view.measureSlideTravelHeight() + root.settings.effectiveEdgeMargin)
        onRevealing: slideGeometry.capture(visibilityController.slideProgress,
            view.measureSlideTravelHeight() + root.settings.effectiveEdgeMargin)
    }
    Native.AutoHideEdge {
        id: nativeEdge
        edge: root.settings.dockEdge
        retainPointer: true
        enabled: root.windowAllowed && visibilityController.edgeMode
        armed: enabled && !visibilityController.surfaceVisible
        width: root.vertical ? Math.max(2, root.settings.metrics.padding) : root.baseLength
        height: root.vertical ? Math.min(root.baseLength, root.panelScreen ? root.panelScreen.height : root.baseLength)
            : Math.max(2, root.settings.metrics.padding)
        screenName: root.panelScreen ? root.panelScreen.name : ""
        onRevealRequested: visibilityController.reveal()
    }
    PunchiDockInputArea {
        id: inputArea
        objectName: "dock-input-area"
        dockEdge: root.settings.dockEdge
        edgeLength: root.baseLength
        hostWidth: root.width
        hostHeight: root.height
        contentBounds: Qt.rect(view.x + view.interactionBounds.x,
            view.y + view.interactionBounds.y, view.interactionBounds.width,
            view.interactionBounds.height)
        surfaceVisible: visibilityController.surfaceVisible
        nativeEdgeAvailable: nativeEdge.available
        edgeThickness: Math.max(2, root.settings.metrics.padding)
        enabled: root.windowAllowed && visibilityController.edgeMode
        onEntered: visibilityController.reveal()
    }
    // A file dragged to the edge reveals the hidden dock. It uses its own edge
    // strip because inputArea collapses to width 0 when nativeEdge is active
    // on KWin Wayland, and KWin's screen-edge protocol does not fire during DnD.
    DropArea {
        id: edgeDrop
        readonly property real thickness: Math.max(4, root.settings.metrics.padding)
        readonly property real stripLength: root.vertical
            ? Math.min(root.height, Math.max(root.baseLength, root.settings.itemSize))
            : Math.min(root.width, Math.max(root.baseLength, root.settings.itemSize))
        x: root.settings.dockEdge === "right" ? Math.max(0, root.width - thickness)
            : root.vertical ? 0 : Math.max(0, (root.width - stripLength) / 2)
        y: root.settings.dockEdge === "bottom" ? Math.max(0, root.height - thickness)
            : Math.max(0, (root.height - stripLength) / 2)
        width: root.vertical ? thickness : stripLength
        height: root.vertical ? stripLength : thickness
        enabled: root.windowAllowed && !root.menuCovered
            && visibilityController.edgeMode && !visibilityController.surfaceVisible
        onEntered: function(drag) {
            if (!drag.hasUrls) { drag.accepted = false; return }
            visibilityController.reveal()
            drag.accepted = false
        }
    }
    PunchiDockPanelPolicy {
        id: panelPolicy
        mode: root.settings.panelMode
        edgeTriggerAvailable: !(root.settings.avoidInnerEdgeAutoHide && root.screenPolicy
            && root.screenPolicy.isSharedEdge(root.panelScreen, root.settings.dockEdge))
        baseHeight: (view.itemCount > 0 ? view.itemSize : 0) + view.padding
            + (root.vertical ? view.padding : view.bottomContentPadding)
        // The compositor also accounts for the selected edge margin. Never reserve
        // the transparent inward allocation used by wave, bounce and balloons.
        bottomClearance: view.waveBottomReserve
    }
    // One command surface lives in PunchiDockIpc; this window only reports its state.
    function snapshot(): string {
        return JSON.stringify({
            mode: panelPolicy.effectiveMode,
            edge: root.settings.dockEdge,
            vertical: root.vertical,
            windowWidth: root.width,
            screenWidth: root.panelScreen ? root.panelScreen.width : 0,
            dockViewX: view.x,
            dockViewWidth: view.width,
            dockViewHeight: view.height,
            dockItemCount: view.itemCount,
            dockViewVisible: view.visible,
            dockViewOpacity: view.opacity,
            visible: root.visible,
            backingWindowVisible: root.backingWindowVisible,
            requestedVisible: root.requestedVisible,
            screenName: root.panelScreen ? root.panelScreen.name : "",
            screenAllowed: root.screenAllowed,
            desktopAllowed: root.desktopAllowed,
            activityAllowed: root.activityAllowed,
            policyAllowed: root.policyAllowed,
            windowAllowed: root.windowAllowed,
            desktopAvailable: root.desktopPolicy ? root.desktopPolicy.available : false,
            currentDesktopId: root.desktopPolicy ? root.desktopPolicy.currentDesktopId : "",
            currentActivityId: root.desktopPolicy ? root.desktopPolicy.currentActivityId : "",
            layer: root.WlrLayershell.layer,
            exclusiveZone: root.exclusiveZone,
            baseHeight: panelPolicy.baseHeight,
            windowHeight: root.height,
            surfaceVisible: visibilityController.surfaceVisible,
            opacity: visibilityController.opacity,
            slideProgress: visibilityController.boundedSlideProgress,
            slideOffset: root.vertical ? slideTransform.x : slideTransform.y,
            sceneX: view.mapToItem(null, 0, 0).x,
            sceneY: view.mapToItem(null, 0, 0).y,
            restingSceneY: view.y,
            slideDistance: root.slideDistance,
            nativeEdgeAvailable: nativeEdge.available,
            nativeEdgePointerInside: nativeEdge.pointerInside,
            dockPointerInside: inputArea.hovered,
            inputBounds: Qt.rect(inputArea.x, inputArea.y, inputArea.width, inputArea.height),
            overlapAvailable: overlap.available,
            overlapping: overlap.overlapping,
            showingDesktop: overlap.showingDesktop,
            restingRegion: restingGeometry.region,
            reducedMotion: root.settings.effectiveReducedMotion,
            previewState: view.previewState,
            previewIndex: view.previewIndex,
            previewProgress: view.previewProgress,
            previewGeometry: root.settings.windowPreviewGeometry
        })
    }
    function reveal(): bool {
        if (!root.screenAllowed || !root.policyAllowed) return false
        root.requestedVisible = true
        visibilityController.reveal()
        return true
    }
    function focus(): bool {
        if (!root.reveal()) return false
        return view.focusItem(Math.max(0, view.currentIndex))
    }
    // The fullscreen menu is a separate surface that owns the screen while it is
    // open. A dock action returns to the desktop first, so the launch or popup
    // never fights the menu for the pointer; the menu item itself toggles through
    // `menuRequested`.
    function dismissMenu(): void {
        if (root.menuOpen) root.menuDismissRequested()
    }
    PunchiTrashService {
        id: trash
        state: root.services.trashState
        launcher: contextApplicationAdapter
        onOperationRejected: console.warn("Punchi Dock Quickshell: trash operation rejected")
    }
    Connections {
        target: root.services.trashState
        function onOperationFinished(success, error): void {
            if (!success) console.warn("Punchi Dock Quickshell: empty trash failed:", error)
        }
    }
    PunchiTrashConfirmationWindow {
        id: trashConfirmation
        service: trash
        questionText: qsTr("Do you want to permanently delete all items in the Trash?")
        warningText: qsTr("This action cannot be undone.")
        reducedMotion: root.settings.effectiveReducedMotion
    }
    PunchiDockRestingGeometry {
        id: restingGeometry
        dockEdge: root.settings.dockEdge
        screenX: root.panelScreen ? root.panelScreen.x : 0
        screenY: root.panelScreen ? root.panelScreen.y : 0
        screenWidth: root.panelScreen ? root.panelScreen.width : 0
        screenHeight: root.panelScreen ? root.panelScreen.height : 0
        bodyWidth: root.vertical ? panelPolicy.baseHeight : root.baseLength
        bodyHeight: root.vertical ? Math.min(root.baseLength + view.bottomContentPadding,
            root.panelScreen ? root.panelScreen.height : root.baseLength + view.bottomContentPadding) : panelPolicy.baseHeight
        bottomClearance: view.waveBottomReserve
        edgeMargin: root.settings.effectiveEdgeMargin
    }
    PunchiWindowOverlap {
        id: overlap
        source: root.services.runningApplications.visibilityState
        region: restingGeometry.region
    }

    PunchiDesktopApplicationAdapter {
        id: applicationAdapter
        activationItem: view
    }
    PunchiDesktopApplicationAdapter {
        id: contextApplicationAdapter
        // The anchor must live in the dock window that received the input. A
        // popup content item has no window until its own surface opens, so
        // anchoring to the context menu refused every folder activation and
        // every location opened from the folder popup while the menu was
        // closed. The window content item is always in the scene.
        activationItem: root.contentItem
        onFileOperationFailed: function(operation) {
            if (operation === "move to trash") root.showDropError(qsTr("Could not move files to Trash."))
            else if (operation === "copy") root.showDropError(qsTr("Could not copy files."))
            else if (operation === "move") root.showDropError(qsTr("Could not move files."))
            else root.showDropError(qsTr("Could not complete file operation."))
        }
    }
    property bool dropErrorOsdVisible: false
    property string dropErrorOsdMessage: ""
    property int dropErrorOsdRevision: 0
    function showDropError(message: string): void {
        root.dropErrorOsdMessage = message
        root.dropErrorOsdRevision += 1
        root.dropErrorOsdVisible = true
    }
    readonly property var dropErrorOsdItem: dropErrorOsdLoader.item
    LazyLoader {
        id: dropErrorOsdLoader
        active: root.dropErrorOsdVisible && root.screen !== null
        // Load by source URL so offscreen hosts without a PanelWindow backend
        // (and normal startups with zero errors) never resolve the overlay eagerly.
        source: "PunchiDockStatusOsd.qml"
    }
    Binding {
        target: root.dropErrorOsdItem
        property: "screen"
        value: root.screen
        when: root.dropErrorOsdItem !== null
    }
    Binding {
        target: root.dropErrorOsdItem
        property: "messageText"
        value: root.dropErrorOsdMessage
        when: root.dropErrorOsdItem !== null
    }
    Binding {
        target: root.dropErrorOsdItem
        property: "triggerRevision"
        value: root.dropErrorOsdRevision
        when: root.dropErrorOsdItem !== null
    }
    Binding {
        target: root.dropErrorOsdItem
        property: "reducedMotion"
        value: root.settings.reducedMotion
        when: root.dropErrorOsdItem !== null
    }
    Connections {
        target: root.dropErrorOsdItem
        ignoreUnknownSignals: true
        function onFinished() { root.dropErrorOsdVisible = false }
    }
    PunchiApplicationLaunchService {
        id: contextLauncher
        entries: root.services.dockItems
        adapter: contextApplicationAdapter
        onLaunchRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: desktop action rejected:", appId)
        }
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: desktop action failed:", desktopId, error)
        }
    }

    PunchiApplicationActivationService {
        id: activation
        entries: root.services.dockItems
        launcher: launchService
        newWindowLauncher: newInstanceLauncher
        windowState: root.services.runningApplications
        onActivationRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: window activation rejected:", appId)
        }
    }
    // The menu leader lists applications from the catalogue, not the dock row,
    // so it needs its own launch service over the same native adapter.
    PunchiDesktopApplicationAdapter {
        id: menuAppsAdapter
        activationItem: view
    }
    PunchiApplicationLaunchService {
        id: menuAppsLauncher
        entries: root.services.catalog
        adapter: menuAppsAdapter
        onLaunchRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: menu application rejected:", appId)
        }
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: menu application failed:", desktopId, error)
        }
    }
    property bool contextMenuRequested: false
    readonly property var contextMenu: contextLoader.item
    function openContextMenu(sourceItem, appId, title, position): void {
        if (!root.contextMenu) {
            // The LazyLoader creates the item synchronously on the real path;
            // this one-turn retry keeps a click if it is still being created.
            Qt.callLater(function() { root.openContextMenu(sourceItem, appId, title, position) })
            return
        }
        root.dismissMenu()
        if (root.folderPopup) root.folderPopup.dismiss()
        if (root.recentPopup) root.recentPopup.dismiss()
        root.contextMenu.appId = appId
        contextService.select(appId)
        if (appId.length > 0) root.contextMenu.openForItem(sourceItem, title)
        else root.contextMenu.openAt(sourceItem, position)
    }
    LazyLoader {
        id: contextLoader
        active: root.contextMenuRequested
        component: Component {
            PunchiDockContextPopup {
                id: contextMenu
                settings: root.settings
                minimizeEffectController: root.services.minimizeEffects
                dockEdge: root.settings.dockEdge
                hostWindow: root
                hostBaseHeight: root.vertical ? root.height : root.dockAllocationHeight
                applications: root.services.catalog
                actions: contextService.actions
                recentDocuments: contextService.recentDocuments
                places: contextService.places
                media: contextService.media
                usesPlaces: contextService.usesPlaces
                canLaunchNewWindow: contextService.canLaunchNewWindow
                canPin: contextService.canPin
                pinned: contextService.pinned
                // Window actions are keyed by desktop id; the context service resolved
                // it from the dock row's app id (for example, terminal -> org.kde.konsole).
                windowActions: root.services.runningApplications.revision >= 0
                    ? root.services.runningApplications.windowActions(contextService.desktopId) : ({})
                virtualDesktops: root.services.runningApplications.virtualDesktops
                trashItem: contextMenu.appId === "item:trash"
                canEmptyTrash: trash.canEmpty
                onSettingsRequested: root.settingsRequested()
                onActionRequested: function(appId, actionId) { contextLauncher.launchAction(appId, actionId) }
                onPlaceRequested: function(resource) { contextService.openPlace(resource) }
                onMorePlacesRequested: contextService.showMorePlaces()
                onPlacesGroupRequested: function(group) { contextService.enterPlacesGroup(group) }
                onPlacesBackRequested: contextService.leavePlacesGroup()
                onRecentRequested: function(resource) { contextService.openRecent(resource) }
                onForgetRecentRequested: contextService.forgetRecent()
                onNewWindowRequested: contextService.openNewWindow()
                onApplicationRequested: function(appId) { menuAppsLauncher.launch(appId) }
                onOpenMenuRequested: root.menuRequested(root.panelScreen ? root.panelScreen.name : "")
                onRemoveMenuRequested: root.settings.menuShowDockButton = false
                onPinRequested: contextService.pin()
                onUnpinRequested: contextService.unpin()
                onWindowActionRequested: function(action, virtualDesktop) {
                    if (root.services.runningApplications.windowActivation.requestWindowAction(contextMenu.appId, action, virtualDesktop) === 0)
                        console.warn("Punchi Dock Quickshell: window action request rejected:", action)
                }
                onMediaCommandRequested: function(command) { contextService.controlMedia(command) }
                onFolderSortRequested: function(appId, sortMode) { root.settings.setContainerSortMode(appId, sortMode) }
                onFolderLayoutRequested: function(appId, layout) { root.settings.setContainerLayout(appId, layout) }
                onRecentLayoutRequested: function(layout) { root.settings.recentApplicationsContainerLayout = layout }
                onOpenFolderRequested: {
                    const entry = root.settings.container(contextMenu.appId)
                    if (entry && entry.path.length > 0) contextApplicationAdapter.openFolderPath(entry.path)
                    else if (entry && entry.id === "home") contextApplicationAdapter.openHome()
                    else contextApplicationAdapter.openDownloads()
                }
                onOpenTrashRequested: trash.open()
                onEmptyTrashRequested: trash.requestEmpty()
                onAutoHideRequested: root.settings.panelMode = root.settings.panelMode === "autohide" ? "overlay" : "autohide"
                onMagnificationRequested: root.settings.magnificationEnabled = !root.settings.magnificationEnabled
                onDockEdgeRequested: function(edge) { root.settings.dockEdge = edge }
                onMinimizeEffectRequested: function(effect) {
                    if (effect === "none" || effect === "squash" || effect === "magiclamp") {
                        const unchanged = root.settings.minimizeEffect === effect
                        root.settings.minimizeEffect = effect
                        if (unchanged && !root.services.minimizeEffects.setEffect(effect))
                            console.warn("Punchi Dock Quickshell: KWin minimize effect update failed")
                    } else if (!root.services.minimizeEffects.setEffect(effect)) {
                        console.warn("Punchi Dock Quickshell: KWin minimize effect update failed")
                    }
                }
            }
        }
    }
    PunchiApplicationContextService {
        id: contextService
        entries: root.services.dockItems
        adapter: contextApplicationAdapter
        settings: root.preferences
        onRequestRejected: function(appId) { console.warn("Punchi Dock Quickshell: context request rejected:", appId) }
    }
    PunchiApplicationLaunchService {
        id: launchService
        entries: root.services.dockItems
        adapter: applicationAdapter
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: KDE application launch failed:", desktopId, error)
            root.applicationLaunchFinished(desktopId, success, error)
        }
        onLaunchRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: application activation rejected:", appId)
        }
    }
    PunchiDesktopApplicationAdapter { id: newInstanceAdapter; activationItem: view }
    PunchiApplicationLaunchService {
        id: newInstanceLauncher
        entries: root.services.dockItems
        adapter: newInstanceAdapter
        onLaunchRejected: function(appId) { console.warn("Punchi Dock Quickshell: new window rejected:", appId) }
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: new window failed:", desktopId, error)
        }
    }
    Connections {
        target: launchService
        function onLaunchDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }
    Connections {
        target: contextLauncher
        function onLaunchDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }
    Connections {
        target: newInstanceLauncher
        function onLaunchDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }
    Connections {
        target: activation
        function onActivationDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }
    Connections {
        target: menuAppsLauncher
        function onLaunchDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }
    PunchiDesktopApplicationAdapter { id: recentApplicationAdapter; activationItem: view }
    // The container lists entries the dock row no longer carries, so the popup
    // launches through the selection itself and still records the access.
    PunchiApplicationLaunchService {
        id: recentLauncher
        entries: root.recentApplications.selection
        adapter: recentApplicationAdapter
        onLaunchRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: recent application activation rejected:", appId)
        }
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: recent application launch failed:", desktopId, error)
        }
    }
    Connections {
        target: recentLauncher
        function onLaunchDispatched(appId) { root.recentApplications.recordAccess(appId) }
    }

    property bool folderPopupRequested: false
    readonly property var folderPopup: folderLoader.item
    LazyLoader {
        id: folderLoader
        active: root.folderPopupRequested
        component: Component {
            PunchiFolderContainerPopup {
                id: folderPopup
                objectName: "downloadsPopup"
                readyContainerIds: root.services.folderPrefetch.readyContainerIds
                onOpened: if (container) root.services.folderPrefetch.noteOpened(container)
                hostWindow: root
                hostBaseHeight: root.dockAllocationHeight
                settings: root.preferences
                opener: contextApplicationAdapter
                clipboardService: root.services.clipboard
            }
        }
    }
    Connections {
        target: root.settings
        function onPinnedIdsChanged() {
            if (root.folderPopup && !root.settings.container(root.folderPopup.appId))
                root.folderPopup.dismiss()
        }
    }
    property bool recentPopupRequested: false
    readonly property var recentPopup: recentLoader.item
    LazyLoader {
        id: recentLoader
        active: root.recentPopupRequested
        component: Component {
            PunchiRecentApplicationsPopup {
                id: recentPopup
                objectName: "recentApplicationsPopup"
                hostWindow: root
                hostBaseHeight: root.dockAllocationHeight
                settings: root.preferences
                selection: root.recentApplications.selection
                onActivateRequested: function(appId) {
                    recentLauncher.launch(appId)
                    if (root.recentPopup) root.recentPopup.dismiss()
                }
            }
        }
    }
    Connections {
        target: root.settings
        // Either choice rebuilds the dock row; an open popup would then point at
        // an item that is gone.
        function onRecentApplicationsPresentationChanged() { if (root.recentPopup) root.recentPopup.dismiss() }
        function onRecentApplicationsEnabledChanged() { if (root.recentPopup) root.recentPopup.dismiss() }
    }
    function openFolderPopup(tile, appId, container, fromKeyboard): void {
        root.folderPopupRequested = true
        if (!root.folderPopup) {
            Qt.callLater(function() { root.openFolderPopup(tile, appId, container, fromKeyboard) })
            return
        }
        root.folderPopup.toggleForItem(tile, appId, container, fromKeyboard)
    }
    function openRecentPopup(tile, fromKeyboard): void {
        root.recentPopupRequested = true
        if (!root.recentPopup) {
            Qt.callLater(function() { root.openRecentPopup(tile, fromKeyboard) })
            return
        }
        root.recentPopup.toggleForItem(tile, fromKeyboard)
    }
    readonly property real previewRestingScreenX: root.panelScreen
        ? root.panelScreen.x + (root.width - view.restingWidth) / 2 : 0
    readonly property real previewRestingScreenY: root.panelScreen
        ? root.panelScreen.y + root.panelScreen.height - view.height - root.settings.effectiveEdgeMargin : 0
    readonly property real restingViewX: root.settings.dockEdge === "right"
        ? root.width - view.width - root.edgeClearance
        : root.vertical ? root.edgeClearance : (root.width - view.width) / 2
    PunchiDockView {
        id: view
        objectName: "dock-view"
        applicationState: root.services.runningApplications
        updateState: root.updateNotice
        contextMenuOpen: (root.contextMenu ? root.contextMenu.visible || root.contextMenu.preparingToShow : false)
            || (root.folderPopup ? root.folderPopup.visible || root.folderPopup.preparingToShow : false)
            || (root.recentPopup ? root.recentPopup.visible || root.recentPopup.preparingToShow : false)
        openContainerId: root.folderPopup ? root.folderPopup.openAppId : ""
        onContextMenuRequested: function(sourceItem, appId, title, position) {
            root.contextMenuRequested = true
            root.openContextMenu(sourceItem, appId, title, position)
        }
        dockEdge: root.settings.dockEdge
        sceneTranslation: Qt.point(slideTransform.x, slideTransform.y)
        availableLength: root.vertical ? root.height : 0
        width: implicitWidth
        height: implicitHeight
        x: root.restingViewX + (!root.vertical ? view.previewHorizontalOffset : 0)
        y: root.vertical ? (root.height - height) / 2 + view.contentCenterOffset
            : root.height - height - root.edgeClearance
        visible: root.windowAllowed && visibilityController.surfaceVisible && !root.menuCovered
        opacity: !root.windowAllowed || root.menuCovered ? 0
            : !visibilityController.edgeMode ? 1
            : root.settings.effectiveReducedMotion ? visibilityController.opacity
            : Math.min(1, visibilityController.boundedSlideProgress / 0.45)
        transform: [
            Scale {
                id: slideScale
                readonly property real factor: visibilityController.edgeMode && !root.settings.effectiveReducedMotion
                    ? 0.93 + 0.07 * visibilityController.slideProgress : 1
                origin.x: root.settings.dockEdge === "left" ? view.surfaceBounds.x
                    : root.settings.dockEdge === "right" ? view.surfaceBounds.x + view.surfaceBounds.width
                    : view.surfaceBounds.x + view.surfaceBounds.width / 2
                origin.y: root.vertical ? view.surfaceBounds.y + view.surfaceBounds.height / 2
                    : view.surfaceBounds.y + view.surfaceBounds.height
                xScale: factor
                yScale: factor
            },
            Translate {
                id: slideTransform
                // The visual slide uses the raw progress so the entry settle can
                // pass the resting position. Mask and controller visibility keep
                // the bounded value, and the input region does not follow the bounce.
                x: visibilityController.edgeMode && root.vertical
                    ? (root.settings.dockEdge === "left" ? -1 : 1)
                        * (1 - visibilityController.slideProgress) * root.slideDistance : 0
                y: visibilityController.edgeMode && !root.vertical
                    ? (1 - visibilityController.slideProgress) * root.slideDistance : 0
            }
        ]
        entries: root.services.dockItems
        itemSize: root.settings.itemSize
        iconSize: root.settings.iconSize
        itemSpacing: root.settings.spacing
        padding: root.settings.padding
        surfaceRadius: root.settings.surfaceRadius
        bottomContentPadding: root.settings.bottomContentPadding
        magnificationEnabled: root.settings.effectiveMagnificationEnabled
        previewGeometry: root.settings.windowPreviewGeometry
        previewShowArrows: root.settings.windowPreviewShowArrows
        previewAvailableFrame: root.panelScreen ? Qt.rect(
            root.panelScreen.x + root.settings.effectiveEdgeMargin - root.previewRestingScreenX,
            root.panelScreen.y + root.settings.effectiveEdgeMargin - root.previewRestingScreenY,
            root.panelScreen.width - root.settings.effectiveEdgeMargin * 2,
            root.panelScreen.height - root.settings.effectiveEdgeMargin * 2) : Qt.rect(0, 0, 0, 0)
        reducedMotion: root.settings.effectiveReducedMotion
        windowMinimizeReaction: root.settings.windowMinimizeReaction
        screenName: root.panelScreen ? root.panelScreen.name : ""
        minimizeGeometryEligible: root.windowAllowed && root.panelScreen !== null
        minimizeGeometryHidden: !visibilityController.surfaceVisible
        screenWidth: root.panelScreen ? root.panelScreen.width : 0
        screenHeight: root.panelScreen ? root.panelScreen.height : 0
        screenOriginX: root.restingViewX + root.dockMargins.left - root.dockMargins.right
        screenOriginY: root.vertical ? view.y + Math.min(root.topReserve,
                root.panelScreen ? Math.max(0, root.panelScreen.height - root.height) : 0)
            : (root.panelScreen ? root.panelScreen.height - view.height - root.edgeClearance
                - root.dockMargins.bottom : view.y)
        maximumIconScale: root.settings.effectiveMaximumIconScale
        waveEnterDuration: root.settings.waveEnterDuration
        waveLeaveDuration: root.settings.waveLeaveDuration
        clickDuration: root.settings.clickDuration
        onSettingsRequested: {
            root.dismissMenu()
            root.settingsRequested()
        }
        onItemActivated: function(appId) {
            if (root.contextMenu) root.contextMenu.dismiss()
            // The menu leader opens the fullscreen menu instead of launching an
            // application; the controller decides which screen owns it.
            if (appId === "item:menu") {
                if (root.folderPopup) root.folderPopup.dismiss()
                if (root.recentPopup) root.recentPopup.dismiss()
                root.menuRequested(root.panelScreen ? root.panelScreen.name : "")
                return
            }
            root.dismissMenu()
            const container = root.settings.container(appId)
            const tile = view.itemForId(appId)
            // Enter on a focused launcher keeps its band; a pointer click does not
            // turn the first row into a keyboard row.
            const fromKeyboard = view.keyboardActivation(tile)
            if (container) root.openFolderPopup(tile, appId, container, fromKeyboard)
            else if (appId === "item:recent") root.openRecentPopup(tile, fromKeyboard)
            else {
                if (root.folderPopup) root.folderPopup.dismiss()
                if (root.recentPopup) root.recentPopup.dismiss()
                if (appId === "item:trash") trash.open()
                else activation.activate(appId)
            }
        }
        onItemNewWindowRequested: function(appId) {
            root.dismissMenu()
            if (root.folderPopup) root.folderPopup.dismiss()
            if (root.recentPopup) root.recentPopup.dismiss()
            if (!appId.startsWith("item:")) activation.newWindow(appId)
            if (root.contextMenu) root.contextMenu.dismiss()
        }
        onItemCloseRequested: function(appId) {
            const desktopId = root.services.runningApplications.desktopIdFor(appId) || appId
            if (desktopId.length > 0
                    && root.services.runningApplications.windowActivation.requestWindowAction(
                        desktopId, "close", null) === 0)
                console.warn("Punchi Dock Quickshell: window action request rejected:", "close")
        }
        onCloseRequested: if (!root.configuring) root.requestedVisible = false

        // File drops
        dropAcceptor: function(appId, urls) { return root.dropAccepts(appId, urls) }
        dropAcceptanceBatch: function(appIds, urls) { return root.dropAcceptsBatch(appIds, urls) }
        onFilesDropped: function(appId, urls) { root.dropFiles(appId, urls) }
        onDropDwellActivationRequested: function(appId) {
            const desktopId = activation.desktopIdFor(appId)
            if (desktopId.length > 0) root.services.runningApplications.activatePreviewWindow("", desktopId)
        }
    }
    function dropFolderUrl(appId: string): url {
        const container = root.settings.container(appId)
        if (!container) return ""
        return contextApplicationAdapter.folderUrl(String(container.id || ""), String(container.path || ""))
    }
    function dropAcceptsBatch(appIds, urls): var {
        const result = {}
        const desktopIds = []
        const appsByDesktopId = ({})
        const trashOk = appIds.indexOf("item:trash") >= 0
            ? contextApplicationAdapter.canTrashUrls(urls) : false
        for (let i = 0; i < appIds.length; ++i) {
            const appId = String(appIds[i] || "")
            if (appId === "item:trash") {
                result[appId] = trashOk
            } else if (root.settings.container(appId)) {
                result[appId] = contextApplicationAdapter.canTransferUrls(urls, root.dropFolderUrl(appId))
            } else if (appId.startsWith("item:")) {
                result[appId] = false
            } else {
                const desktopId = activation.desktopIdFor(appId)
                if (desktopId.length > 0) {
                    if (!appsByDesktopId[desktopId]) {
                        appsByDesktopId[desktopId] = []
                        desktopIds.push(desktopId)
                    }
                    appsByDesktopId[desktopId].push(appId)
                }
                result[appId] = false
            }
        }
        if (desktopIds.length > 0) {
            const accepted = contextApplicationAdapter.openableDesktopIds(desktopIds, urls)
            for (let j = 0; j < accepted.length; ++j) {
                const list = appsByDesktopId[accepted[j]] || []
                for (let k = 0; k < list.length; ++k) result[list[k]] = true
            }
        }
        return result
    }
    function dropAccepts(appId: string, urls): bool {
        if (appId === "item:trash") return contextApplicationAdapter.canTrashUrls(urls)
        if (root.settings.container(appId))
            return contextApplicationAdapter.canTransferUrls(urls, root.dropFolderUrl(appId))
        if (appId.startsWith("item:")) return false
        const desktopId = activation.desktopIdFor(appId)
        return desktopId.length > 0 && contextApplicationAdapter.canOpenUrls(desktopId, urls)
    }
    function dropFiles(appId: string, urls): void {
        let ok = false
        if (appId === "item:trash") ok = contextApplicationAdapter.trashUrls(urls)
        else if (root.settings.container(appId))
            ok = contextApplicationAdapter.transferUrls(urls, root.dropFolderUrl(appId))
        else {
            const desktopId = activation.desktopIdFor(appId)
            ok = desktopId.length > 0 && contextApplicationAdapter.openUrls(desktopId, urls)
        }
        if (!ok) console.warn("Punchi Dock Quickshell: drop rejected for", appId)
    }
}
