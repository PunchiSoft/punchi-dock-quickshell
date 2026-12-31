// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import "../../config"
import "../../config/PunchiPanelLayers.js" as PunchiPanelLayers
import "../../config/PunchiMotion.js" as PunchiMotion
import "../../config/PunchiMenuGeometry.js" as PunchiMenuGeometry
import "../../config/PunchiDefaultProfile.js" as PunchiDefaultProfile
import "../../components"
import "../../services"
import "../../adapters/kde"

// Fullscreen application menu on one screen. It is a layer surface that takes
// the keyboard only while it is open, so the dock keeps its own input and the
// desktop is never stolen while the menu is closed. When the dock stays over the
// menu, the menu uses the top layer so the dock can take the overlay layer above
// it; otherwise the menu keeps the overlay layer.
PanelWindow {
    id: root
    readonly property ShellScreen panelScreen: root.screen

    required property PunchiShellSettings settings
    required property var menuController
    required property var applications
    property var distribution: null
    // Live state published by the top-bar instance on this same screen.
    readonly property int topBarRevision: root.menuController
        ? root.menuController.topBarRevision : 0
    readonly property bool topBarVisible: {
        const revision = root.topBarRevision
        return root.menuController && root.screenKey.length > 0
            && root.menuController.topBarVisible(root.screenKey)
    }

    readonly property string screenKey: root.panelScreen ? root.panelScreen.name : ""
    readonly property bool open: root.menuController
        ? root.menuController.isOpen(root.screenKey) : false
    // The shell assigns `settings` while the delegate is being created, so a
    // binding can be evaluated once before that assignment. The profile default
    // keeps those first evaluations silent and identical to the stored value.
    readonly property var profileDefaults: PunchiDefaultProfile.profile
    readonly property bool motionEnabled: !(root.settings
        ? root.settings.effectiveReducedMotion : root.profileDefaults.reducedMotion)
    // One shared session-intent service; the top panel and this menu read the same
    // capability state and never create a second KDE adapter.
    property var sessionActions: null
    property var memoryControl: null
    property var runningApplications: null
    readonly property var windowVisibility: root.runningApplications
        ? root.runningApplications.visibilityState : null
    readonly property string activeWindowToken: root.windowVisibility
        && root.windowVisibility.available
        ? String(root.windowVisibility.activeWindowToken || "") : ""
    readonly property bool showingDesktop: !!(root.windowVisibility
        && root.windowVisibility.available && root.windowVisibility.showingDesktop)
    readonly property string currentDesktopKey: root.runningApplications
        && root.runningApplications.available
        ? (root.runningApplications.currentDesktopIds || []).join(",") : ""
    property bool dismissalArmed: false
    property string openedActiveWindowToken: ""
    property string openedDesktopKey: ""
    // The Menu settings presentation. A profile without the field keeps the
    // reference header.
    readonly property bool compactPresentation: root.settings
        ? root.settings.menuPresentation === "compact"
        : root.profileDefaults.menuPresentation === "compact"
    // The view fits the seven-column, five-row reference with a proportional
    // scale, so the column count only drops on a screen too narrow for the
    // reference pitch. The cells stay rectangular; the square selection card
    // lives inside each cell.
    readonly property int gridColumns: Math.max(4, Math.min(7,
        Math.floor(Math.max(1, root.width) / (Kirigami.Units.gridUnit * 8))))
    // One gutter for the menu chrome. The header, the grid and the corner close
    // control share it, so the control keeps the same distance from the top and
    // the side edge instead of inheriting the unequal content margins.
    readonly property int chromeGutter: PunchiMenuGeometry.chromeGutter(
        root.width, root.height, Kirigami.Units.gridUnit)
    readonly property string distributionName: root.distribution
        ? String(root.distribution.name || "") : ""
    readonly property string distributionLogo: root.distribution
        ? String(root.distribution.logo || "") : ""
    // Layer-shell stacks the overlay layer above the top layer. The menu starts
    // over the dock; with Dock over the menu enabled it yields the overlay to
    // the dock while it is open and takes it back after the menu closes, so the
    // dock keeps its place in front of the backdrop as in the reference.
    readonly property bool dockOverMenu: root.settings
        ? root.settings.menuShowDock : root.profileDefaults.menuShowDock
    readonly property bool topBarOverMenu: root.settings
        ? root.settings.topBarOverMenu === true : false
    PunchiMenuTopBarReserve {
        id: topBarReserve
        menuController: root.menuController
        screenKey: root.screenKey
        topBarOverMenu: root.topBarOverMenu
    }
    readonly property bool topBarActuallyOverMenu: root.topBarOverMenu
        && topBarReserve.topBarVisible && root.settings && root.settings.topBarEnabled
    readonly property real dockOverlayReserve: topBarReserve.reserve

    // The surface outlives `open` for the closing fade, and the dock has to stay
    // above it for that whole time.
    onVisibleChanged: {
        if (root.menuController)
            root.menuController.setMapped(root.screenKey, root.visible)
        if (!root.visible && root.memoryControl)
            root.memoryControl.scheduleTrim(2500)
    }
    function armDismissal(): void {
        root.openedActiveWindowToken = root.activeWindowToken
        root.openedDesktopKey = root.currentDesktopKey
        root.dismissalArmed = root.open
    }
    onOpenChanged: {
        if (root.open) root.armDismissal()
        else root.dismissalArmed = false
    }
    onShowingDesktopChanged: {
        if (root.open && root.dismissalArmed && root.showingDesktop && root.menuController)
            root.menuController.close()
    }
    onCurrentDesktopKeyChanged: {
        if (root.open && root.dismissalArmed
                && root.currentDesktopKey !== root.openedDesktopKey
                && root.menuController)
            root.menuController.close()
    }
    onActiveWindowTokenChanged: {
        if (!root.open || !root.dismissalArmed || !root.menuController) return
        if (root.activeWindowToken.length > 0
                && root.activeWindowToken !== root.openedActiveWindowToken)
            root.menuController.close()
    }
    Component.onCompleted: if (root.open) root.armDismissal()
    Component.onDestruction: if (root.menuController)
        root.menuController.setMapped(root.screenKey, false)

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    // No `exclusiveZone`: assigning it forces ExclusionMode.Normal, which places
    // the surface inside the area other panels reserved instead of covering the
    // screen. Ignore reserves nothing and ignores their reservations.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Stay mapped while the closing fade runs, then leave the compositor alone.
    visible: root.open || backdrop.opacity > 0.001
    // Distinct layers make the result independent of surface creation order:
    // when the top bar is above the menu it takes Overlay, so the menu must stay
    // in Top; the bottom dock policy still selects Top for its own overlay.
    // qmllint disable unqualified
    WlrLayershell.layer: PunchiPanelLayers.menuUsesTop(
        root.topBarOverMenu, root.topBarActuallyOverMenu,
        root.dockOverMenu) ? WlrLayer.Top : WlrLayer.Overlay
    // qmllint enable unqualified
    WlrLayershell.namespace: "punchi-menu"
    WlrLayershell.keyboardFocus: root.open
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // The launch adapter needs the surface that received the click: on Wayland
    // the activation token comes from a visible window, so it belongs to this
    // menu surface and not to a shared service.
    PunchiDesktopApplicationAdapter {
        id: launchAdapter
        activationItem: content
    }
    PunchiApplicationLaunchService {
        id: launcher
        entries: root.applications
        adapter: launchAdapter
        onLaunchRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: menu launch rejected:", appId)
        }
        onLaunchCompleted: function(desktopId, success, error) {
            if (!success) console.warn("Punchi Dock Quickshell: menu launch failed:", desktopId, error)
        }
    }
    PunchiMenuState {
        id: applicationMenuState
        // The catalogue-derived search index and row model are only useful while
        // the surface is mapped. Keeping the closed menu's state empty releases
        // those arrays until the menu opens.
        applications: root.visible ? root.applications : []
        columns: root.gridColumns
        applicationOrder: root.settings
            ? root.settings.menuApplicationOrder
            : root.profileDefaults.menuApplicationOrder
    }
    // One selection serves the context surface: the same native queries the
    // dock uses, over the full catalogue instead of the pinned rows.
    PunchiApplicationContextService {
        id: contextService
        entries: root.applications
        adapter: launchAdapter
        settings: root.settings
        onRequestRejected: function(appId) {
            console.warn("Punchi Dock Quickshell: menu context request rejected:", appId)
        }
    }

    Connections {
        // The header owns one plain text property so both presentations can bind
        // to it; the menu state stays the model and pushes resets and seeds back.
        target: applicationMenuState
        function onSearchTextChanged() {
            if (header.searchText !== applicationMenuState.searchText)
                header.setSearchText(applicationMenuState.searchText)
        }
    }

    PunchiMenuBackdrop {
        id: backdrop
        active: root.open
        blurEnabled: root.settings
            ? root.settings.menuBackgroundBlurEnabled
            : root.profileDefaults.menuBackgroundBlurEnabled
        backgroundOpacity: root.settings
            ? root.settings.menuBackgroundOpacity
            : root.profileDefaults.menuBackgroundOpacity
        motionEnabled: root.motionEnabled
        // In the compact presentation the first background click collapses the
        // merged islands; a click while they are already apart closes the menu.
        onClicked: root.closeOrCollapse()
    }

    // One decision owner for Escape and the backdrop click, so both routes agree
    // on collapsing before closing.
    function closeOrCollapse(): void {
        if (root.compactPresentation && header.searchMerged) {
            header.collapseCompactSearch(true)
            content.forceActiveFocus()
            return
        }
        root.menuController.close()
    }

    FocusScope {
        id: content
        anchors.fill: parent
        anchors.leftMargin: root.chromeGutter
        anchors.rightMargin: root.chromeGutter
        anchors.topMargin: root.chromeGutter + root.dockOverlayReserve
        // The bottom keeps the dock's room, which is larger than the gutter.
        anchors.bottomMargin: Kirigami.Units.gridUnit * 4
        opacity: root.open ? 1.0 : 0.0
        scale: root.open || !root.motionEnabled ? 1.0 : 0.97
        transformOrigin: Item.Center
        focus: root.open

        // The content opens on the shared strong ease-out and leaves on the exit
        // curve; the theme still owns both durations.
        Behavior on opacity {
            enabled: root.motionEnabled
            NumberAnimation {
                duration: root.open ? Kirigami.Units.longDuration
                    : Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.open ? PunchiMotion.enter : PunchiMotion.exit
            }
        }
        Behavior on scale {
            enabled: root.motionEnabled
            NumberAnimation {
                duration: root.open ? Kirigami.Units.longDuration
                    : Kirigami.Units.shortDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.open ? PunchiMotion.enter : PunchiMotion.exit
            }
        }

        Column {
            id: layout
            anchors.fill: parent
            spacing: Kirigami.Units.largeSpacing

            PunchiMenuHeader {
                id: header
                width: parent.width
                distributionName: root.distributionName
                distributionLogo: root.distributionLogo
                showDistributionName: root.settings
                    ? root.settings.menuShowDistributionName
                    : root.profileDefaults.menuShowDistributionName
                textShadow: true
                closeButtonPosition: root.settings
                    ? root.settings.menuCloseButtonPosition
                    : root.profileDefaults.menuCloseButtonPosition
                motionEnabled: root.motionEnabled
                compactPresentation: root.compactPresentation
                showSessionControls: root.settings
                    ? root.settings.menuShowSessionControls
                    : root.profileDefaults.menuShowSessionControls
                hoverAnimation: root.settings
                    ? root.settings.menuHoverAnimation
                    : root.profileDefaults.menuHoverAnimation
                sessionActions: root.sessionActions
                onSearchEdited: function(text) { applicationMenuState.searchText = text }
                onCloseRequested: root.menuController.close()
                onSearchFocusRequested: header.focusSearch()
                onSearchCollapsed: content.forceActiveFocus()
                onEscapeRequested: root.closeOrCollapse()
                onSessionActionRequested: function(action) {
                    if (!root.sessionActions) return
                    if (!root.sessionActions.request(action))
                        console.warn("Punchi Dock Quickshell: session action rejected:", action)
                }
            }

            PunchiMenuSections {
                id: sections
                width: parent.width
                height: Math.max(0, layout.height - header.height
                    - layout.spacing)
                menuState: applicationMenuState
                active: root.open
                // Keep the rows through the closing fade, then release every
                // delegate once the surface is unmapped.
                materialized: root.open || root.visible
                motionEnabled: root.motionEnabled
                showLabels: root.settings
                    ? root.settings.menuShowLabels : root.profileDefaults.menuShowLabels
                textShadow: true
                showScrollBar: root.settings
                    ? root.settings.menuShowScrollBar
                    : root.profileDefaults.menuShowScrollBar
                iconScale: root.settings
                    ? root.settings.menuIconScale : root.profileDefaults.menuIconScale
                hoverAnimation: root.settings
                    ? root.settings.menuHoverAnimation
                    : root.profileDefaults.menuHoverAnimation
                onLaunchRequested: function(index) {
                    const application = applicationMenuState.filtered[index]
                    if (!application) return
                    const appId = String(application.appId || "")
                    if (appId.length === 0) return
                    launcher.launch(appId)
                    root.menuController.close()
                }
                onContextRequested: function(index, position) {
                    const application = applicationMenuState.filtered[index]
                    if (!application) return
                    const appId = String(application.appId || "")
                    if (appId.length === 0) return
                    contextService.select(appId)
                    if (contextService.appId.length === 0) {
                        appContext.close()
                        return
                    }
                    appContext.openFor(sections,
                        String(application.name || application.title || ""), position)
                }
            }
        }

        Keys.onEscapePressed: root.closeOrCollapse()
        Keys.onLeftPressed: { sections.takeKeyboardEmphasis(); applicationMenuState.moveHorizontal(-1) }
        Keys.onRightPressed: { sections.takeKeyboardEmphasis(); applicationMenuState.moveHorizontal(1) }
        Keys.onUpPressed: { sections.takeKeyboardEmphasis(); applicationMenuState.moveVertical(-1) }
        Keys.onDownPressed: { sections.takeKeyboardEmphasis(); applicationMenuState.moveVertical(1) }
        Keys.onPressed: function(event) {
            sections.takeKeyboardEmphasis()
            if (event.key === Qt.Key_Menu
                    || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
                sections.openContextForCurrent()
                event.accepted = true
            }
            else if (event.key === Qt.Key_PageDown) { applicationMenuState.selectPage(1); event.accepted = true }
            else if (event.key === Qt.Key_PageUp) { applicationMenuState.selectPage(-1); event.accepted = true }
            else if (event.key === Qt.Key_Home) { applicationMenuState.selectFirst(); event.accepted = true }
            else if (event.key === Qt.Key_End) { applicationMenuState.selectLast(); event.accepted = true }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                const application = applicationMenuState.currentApplication
                if (application) {
                    const appId = String(application.appId || "")
                    if (appId.length > 0) {
                        launcher.launch(appId)
                        root.menuController.close()
                    }
                }
                event.accepted = true
            } else if (event.text.length > 0
                    && !header.searchText.length && !header.activeFocus
                    && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                // The grid owns the key event, so focus alone would drop the
                // first character: seed the search state and then move focus.
                applicationMenuState.searchText = event.text
                header.focusSearch()
            }
        }

        Connections {
            // A `var` property starts as undefined, and assigning that to a
            // QObject target warns; an explicit null keeps the first evaluation
            // silent until the shell sets the controller.
            target: root.menuController !== undefined ? root.menuController : null
            ignoreUnknownSignals: true
            function onOpened(screenKey) {
                if (screenKey !== root.screenKey) return
                applicationMenuState.reset()
                header.resetCompactState()
                if (root.compactPresentation)
                    Qt.callLater(function() { content.forceActiveFocus() })
                else
                    Qt.callLater(header.focusSearch)
            }
        }
    }

    // Application actions open over the whole menu surface, so the grid stays
    // visible behind them and a click outside closes only this menu.
    PunchiMenuAppContext {
        id: appContext
        anchors.fill: parent
        property bool menuOpen: root.open
        onMenuOpenChanged: if (!menuOpen) close(false)
        motionEnabled: root.motionEnabled
        textShadow: true
        actions: contextService.actions
        recentDocuments: contextService.recentDocuments
        places: contextService.places
        usesPlaces: contextService.usesPlaces
        canLaunchNewWindow: contextService.canLaunchNewWindow
        canPin: contextService.canPin
        pinned: contextService.pinned
        canEditApplication: contextService.canEditApplication
        onClosed: content.forceActiveFocus(Qt.PopupFocusReason)
        onSecondaryClickOutside: function(position) {
            const local = sections.mapFromItem(appContext, position.x, position.y)
            if (!sections.requestContextAt(local)) appContext.close()
        }
        onLaunchRequested: {
            launcher.launch(contextService.appId)
            appContext.close(false)
            root.menuController.close()
        }
        onActionRequested: function(actionId) {
            launcher.launchAction(contextService.appId, actionId)
            appContext.close(false)
            root.menuController.close()
        }
        onNewWindowRequested: {
            contextService.openNewWindow()
            appContext.close(false)
            root.menuController.close()
        }
        onPlaceRequested: function(resource) {
            contextService.openPlace(resource)
            appContext.close(false)
            root.menuController.close()
        }
        onMorePlacesRequested: contextService.showMorePlaces()
        onPlacesGroupRequested: function(group) { contextService.enterPlacesGroup(group) }
        onPlacesBackRequested: contextService.leavePlacesGroup()
        onRecentRequested: function(resource) {
            contextService.openRecent(resource)
            appContext.close(false)
            root.menuController.close()
        }
        onForgetRecentRequested: contextService.forgetRecent()
        onPinRequested: {
            contextService.pin()
            appContext.close()
        }
        onUnpinRequested: {
            contextService.unpin()
            appContext.close()
        }
        onEditApplicationRequested: {
            contextService.editApplication()
            appContext.close(false)
            root.menuController.close()
        }
    }
}
