// SPDX-License-Identifier: GPL-3.0-or-later
// Shares the tooltip balloon silhouette with compact themed menu rows.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import "../../components"
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: root
    property string itemName: ""
    property var actions: []
    property var recentDocuments: null
    property var places: null
    property var media: null
    property var settings: null
    property bool pointerEmphasis: true

    // Exactly one row paints an emphasis band. Real pointer motion hands it to
    // the pointer; a keyboard focus move hands it back to the keyboard, so a
    // focused row and another hovered row never light up together.
    property point lastPointerPosition: Qt.point(-1, -1)
    HoverHandler {
        onPointChanged: {
            const position = point.position
            if (position.x === root.lastPointerPosition.x
                    && position.y === root.lastPointerPosition.y) return
            root.lastPointerPosition = position
            root.pointerEmphasis = true
        }
    }
    // Window.activeFocusItem is typed as a bare item, so read the focus reason
    // through an untyped helper the linter can follow.
    function focusReasonOf(item): int {
        return item ? item["focusReason"] : Qt.OtherFocusReason
    }
    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() {
            const item = root.Window.activeFocusItem
            if (!item) return
            let ancestor = item
            while (ancestor && ancestor !== root) ancestor = ancestor.parent
            if (!ancestor) return
            const reason = root.focusReasonOf(item)
            root.pointerEmphasis = reason !== Qt.TabFocusReason
                && reason !== Qt.BacktabFocusReason && reason !== Qt.ShortcutFocusReason
        }
    }
    // Popup rows only fade and pulse when a loaded settings object confirms
    // motion is allowed; standalone fixtures keep the instant, final state.
    readonly property bool motionEnabled: root.settings
        ? !root.settings.effectiveReducedMotion : false
    // The switch owns the right-click menu only. Other dock surfaces keep
    // their own shadow.
    readonly property bool textShadow: !!root.settings && root.settings.menuTextShadow
    property var minimizeEffectController: null
    property bool usesPlaces: false
    property bool canLaunchNewWindow: false
    property bool canPin: false
    property bool pinned: false
    property var windowActions: ({})
    property var virtualDesktops: []
    property bool trashItem: false
    property bool dockBackground: false
    // The leading dock item opens the fullscreen menu instead of an
    // application. It gets the application list and two menu actions, not the
    // generic app rows.
    property bool menuLeader: false
    property var applications: null
    readonly property var installedApplications: {
        const result = []
        if (!root.applications) return result
        // Observe the catalog revision so a newly installed app appears.
        const revision = root.applications.revision
        for (let index = 0; index < root.applications.count; ++index) {
            const application = root.applications.get(index)
            if (application && application.installed)
                result.push(application)
        }
        result.sort((first, second) => String(first.name || first.title || "")
            .localeCompare(String(second.name || second.title || "")))
        return result
    }
    // Keep the app list tall enough to be useful while leaving room for the
    // two actions and the dock; the list itself scrolls when the catalogue is
    // longer.
    readonly property real menuApplicationsMaxHeight: Math.min(
        Kirigami.Units.gridUnit * 40,
        Math.max(Kirigami.Units.gridUnit * 12, Screen.height * 0.68))
    // The app list composes like the recent-files section: its rows measure
    // themselves and the section caps its whole width at 24 grid units, so a
    // long name can never widen the balloon past that cap. A name that still
    // does not fit is revealed by the popup row marquee, not by eliding.
    readonly property real menuApplicationsWidth: {
        if (root.installedApplications.length === 0) return 0
        let label = 0
        for (const application of root.installedApplications)
            label = Math.max(label, labelMetrics.advanceWidth(
                String(application.name || application.title || "")))
        return Math.min(Kirigami.Units.gridUnit * 24,
            Math.max(Kirigami.Units.gridUnit * 12,
                label + Kirigami.Units.iconSizes.small
                    + Kirigami.Units.smallSpacing * 6))
    }
    property bool folderItem: false
    property var folderContainer: null
    // The recent-applications container shares the view section of a folder
    // container, but sorts nothing and opens no folder.
    property bool recentContainer: false
    property string recentContainerLayout: ""
    // Presentation the popup really shows, and whether the arc can be offered at
    // all: a vertical panel has no near row to unfold from.
    readonly property string folderLayout: {
        const stored = root.folderContainer && root.folderContainer.layout
            ? String(root.folderContainer.layout) : ""
        return stored === "fan" && root.settings && !root.settings.fanSupported
            ? "grid" : stored
    }
    readonly property bool fanAvailable: !root.settings || root.settings.fanSupported
    property Item folderSortNameAction: null
    property Item recentLayoutFirstAction: null
    property bool canEmptyTrash: false
    property string openDockSubmenu: ""
    // Folder and container choices open as submenus in the same balloon, like
    // the parent dock menu. Empty means the parent menu is showing.
    property string openItemSubmenu: ""
    property string tailEdge: "bottom"
    readonly property bool verticalTail: tailEdge === "left" || tailEdge === "right"
    property real pointerY: height / 2
    property real pointerX: width / 2
    readonly property real pointerHeight: Kirigami.Units.largeSpacing
    readonly property real pointerCenter: surface.pointerCenter
    readonly property real contentPadding: Kirigami.Units.largeSpacing
    signal actionRequested(string actionId)
    signal mediaCommandRequested(string command)
    signal placeRequested(string resource)
    signal morePlacesRequested()
    signal placesGroupRequested(string group)
    signal placesBackRequested()
    signal recentRequested(string resource)
    signal forgetRecentRequested()
    signal newWindowRequested()
    signal unpinRequested()
    signal pinRequested()
    signal windowActionRequested(string action, var virtualDesktop)
    signal settingsRequested()
    signal closeRequested()
    signal applicationRequested(string appId)
    signal openMenuRequested()
    signal removeMenuRequested()
    signal openTrashRequested()
    signal openFolderRequested()
    signal folderSortRequested(string sortMode)
    signal folderLayoutRequested(string layout)
    signal recentLayoutRequested(string layout)
    signal emptyTrashRequested()
    signal autoHideRequested()
    signal magnificationRequested()
    signal dockEdgeRequested(string edge)
    signal minimizeEffectRequested(string effect)
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    readonly property real labelWidth: trashItem
        ? Math.max(labelMetrics.advanceWidth(openTrashAction.text), labelMetrics.advanceWidth(emptyTrashAction.text))
        : actions.reduce(function(width, action) {
        return Math.max(width, labelMetrics.advanceWidth(action.name))
    }, Math.max(labelMetrics.advanceWidth(configureAction.text), dockBackground
        ? Math.max(labelMetrics.advanceWidth(qsTr("Position on Screen")),
            labelMetrics.advanceWidth(qsTr("Minimize Windows Using")), labelMetrics.advanceWidth(qsTr("Automatically Hide Dock")))
        : menuLeader ? Math.max(labelMetrics.advanceWidth(removeMenuAction.text),
            labelMetrics.advanceWidth(showMenuAction.text),
            labelMetrics.advanceWidth(configureMenuAction.text)) : 0))
    implicitWidth: (verticalTail ? pointerHeight : 0) + Math.max(Kirigami.Units.gridUnit * (trashItem ? 8 : 12),
        labelWidth + Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 6 + contentPadding * 2,
        menuApplications.visible ? root.menuApplicationsWidth + contentPadding * 2 : 0,
        recentContent.visible ? Math.min(recentContent.implicitWidth, Kirigami.Units.gridUnit * 24) + contentPadding * 2 : 0,
        placesContent.visible ? placesContent.implicitWidth + contentPadding * 2 : 0,
        dockBackground ? dockAutoHideAction.implicitWidth + contentPadding * 2 : 0,
        dockBackground && dockPositionSubmenu.visible ? dockPositionSubmenu.implicitWidth + contentPadding * 2 : 0,
        dockBackground && minimizeEffectSubmenu.visible ? minimizeEffectSubmenu.implicitWidth + contentPadding * 2 : 0,
        mediaContent.visible ? mediaContent.implicitWidth + contentPadding * 2 : 0,
        windowActionsContent.visible ? windowActionsContent.implicitWidth + contentPadding * 2 : 0,
        canLaunchNewWindow ? newWindowAction.implicitWidth + contentPadding * 2 : 0,
        canPin ? pinAction.implicitWidth + contentPadding * 2 : 0,
        pinned && !trashItem ? unpinAction.implicitWidth + contentPadding * 2 : 0,
        trashItem ? emptyTrashAction.implicitWidth + contentPadding * 2 : 0)
    FontMetrics { id: labelMetrics; font: configureAction.font }
    implicitHeight: rows.implicitHeight + contentPadding * 2 + (verticalTail ? 0 : pointerHeight)
    width: implicitWidth
    height: implicitHeight

    function showItemSubmenu(name: string): void {
        root.openItemSubmenu = name
        const target = name === "sort" ? root.folderSortNameAction
            : root.recentLayoutFirstAction
        const reason = root.pointerEmphasis ? Qt.MouseFocusReason : Qt.TabFocusReason
        Qt.callLater(function() {
            if (target) target.forceActiveFocus(reason)
        })
    }
    function hideItemSubmenu(): void {
        const target = root.openItemSubmenu === "sort"
            ? sortSubmenuAction : viewSubmenuAction
        root.openItemSubmenu = ""
        const reason = root.pointerEmphasis ? Qt.MouseFocusReason : Qt.TabFocusReason
        Qt.callLater(function() {
            if (target) target.forceActiveFocus(reason)
        })
    }
    function resetSubmenus(): void {
        root.openItemSubmenu = ""
    }
    function activateCurrentApplication(): void {
        const entry = root.installedApplications[menuApplications.currentIndex]
        if (entry) root.applicationRequested(String(entry.appId || ""))
    }
    function focusFirst(reason) {
        if (reason === undefined) reason = Qt.MouseFocusReason
        // Opening with the pointer does not paint a band; the keyboard does.
        if (root.menuLeader && menuApplications.count > 0) {
            menuApplications.currentIndex = 0
            menuApplications.forceActiveFocus(reason)
        } else if (root.menuLeader) showMenuAction.forceActiveFocus(reason)
        else if (root.trashItem) openTrashAction.forceActiveFocus(reason)
        else if (root.openItemSubmenu === "sort" && root.folderSortNameAction)
            root.folderSortNameAction.forceActiveFocus(reason)
        else if (root.openItemSubmenu === "view" && root.recentLayoutFirstAction)
            root.recentLayoutFirstAction.forceActiveFocus(reason)
        else if (root.openItemSubmenu.length > 0) itemSubmenuBackAction.forceActiveFocus(reason)
        else if (root.folderItem || root.recentContainer) viewSubmenuAction.forceActiveFocus(reason)
        else if (root.dockBackground && root.settings) dockAutoHideAction.forceActiveFocus(reason)
        else configureAction.forceActiveFocus(reason)
    }
    Keys.onEscapePressed: root.closeRequested()

    PunchiBalloonSurface {
        id: surface
        objectName: "dockContextSurface"
        anchors.fill: parent
        pointerX: root.pointerX
        pointerY: root.pointerY
        tailEdge: root.tailEdge
        tailHeight: root.pointerHeight
        cornerRadius: Kirigami.Units.cornerRadius * 2
    }
    ColumnLayout {
        id: rows
        anchors.fill: parent
        anchors.leftMargin: root.contentPadding + (root.tailEdge === "left" ? root.pointerHeight : 0)
        anchors.rightMargin: root.contentPadding + (root.tailEdge === "right" ? root.pointerHeight : 0)
        anchors.topMargin: root.contentPadding
        anchors.bottomMargin: root.contentPadding + (root.verticalTail ? 0 : root.pointerHeight)
        spacing: Kirigami.Units.smallSpacing
        ListView {
            id: menuApplications
            objectName: "menuLeaderApplications"
            Layout.fillWidth: true
            Layout.preferredHeight: root.installedApplications.length > 0
                ? Math.min(root.menuApplicationsMaxHeight,
                    Math.max(Kirigami.Units.gridUnit * 3, contentHeight)) : 0
            visible: root.menuLeader && root.installedApplications.length > 0
            model: root.installedApplications
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: true
            Keys.onReturnPressed: root.activateCurrentApplication()
            Keys.onEnterPressed: root.activateCurrentApplication()
            rightMargin: appScroll.gutterWidth
            ScrollBar.vertical: PunchiPopupScrollBar {
                id: appScroll
                motionEnabled: root.motionEnabled
            }
            delegate: PunchiPopupActionRow {
                required property var modelData
                objectName: "menuApplication-" + String(modelData.appId || "")
                width: menuApplications.width - menuApplications.rightMargin
                text: String(modelData.name || modelData.title || "")
                icon.name: String(modelData.iconName || "application-x-executable")
                marquee: true
                highlighted: ListView.isCurrentItem
                motionEnabled: root.motionEnabled
                textShadow: root.textShadow
                onClicked: root.applicationRequested(String(modelData.appId || ""))
            }
        }
        PunchiDockContextSeparator {
            visible: root.menuLeader
            Layout.fillWidth: true
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: removeMenuAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "removeMenuAction"
            Layout.fillWidth: true
            visible: root.menuLeader
            text: qsTr("Remove from Dock")
            icon.name: "window-unpin"
            onClicked: root.removeMenuRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: showMenuAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "showMenuAction"
            Layout.fillWidth: true
            visible: root.menuLeader
            text: qsTr("Show PunchiMenu")
            icon.name: "start-here-kde"
            onClicked: root.openMenuRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: configureMenuAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "configureMenuAction"
            Layout.fillWidth: true
            visible: root.menuLeader
            text: qsTr("Configure PunchiDock")
            icon.name: "preferences-system"
            onClicked: root.settingsRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: viewSubmenuAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: root.recentContainer ? "recentViewSubmenu" : "folderViewSubmenu"
            Layout.fillWidth: true
            visible: (root.folderItem || root.recentContainer)
                && root.openItemSubmenu.length === 0
            text: root.recentContainer ? qsTr("Container view") : qsTr("Folder view")
            icon.name: "view-grid"
            submenu: true
            onClicked: root.showItemSubmenu("view")
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: sortSubmenuAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "folderSortSubmenu"
            Layout.fillWidth: true
            visible: root.folderItem && root.openItemSubmenu.length === 0
            text: qsTr("Sort by")
            icon.name: "view-sort-ascending"
            submenu: true
            onClicked: root.showItemSubmenu("sort")
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: itemSubmenuBackAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "backToItemMenuAction"
            Layout.fillWidth: true
            visible: root.openItemSubmenu.length > 0
            text: root.openItemSubmenu === "sort" ? qsTr("Sort by")
                : root.openItemSubmenu === "view"
                    ? (root.recentContainer ? qsTr("Container view") : qsTr("Folder view"))
                : qsTr("Back to menu")
            icon.name: "go-previous"
            onClicked: root.hideItemSubmenu()
        }
        MenuSeparator {
            Layout.fillWidth: true
            visible: root.openItemSubmenu.length > 0
        }
        Repeater {
            model: [
                {mode: "name", label: qsTr("Name"), icon: "format-text-direction-ltr"},
                {mode: "size", label: qsTr("Size"), icon: "view-sort-descending"},
                {mode: "modified", label: qsTr("Date Modified"), icon: "document-open-recent"},
                {mode: "created", label: qsTr("Date Created"), icon: "document-new"},
                {mode: "kind", label: qsTr("Type"), icon: "view-group-symbolic"}
            ]
            delegate: PunchiDockContextAction {
                pointerEmphasis: root.pointerEmphasis
                id: folderSortOption
                motionEnabled: root.motionEnabled
                textShadow: root.textShadow
                required property var modelData
                objectName: "folderSort-" + modelData.mode
                Layout.fillWidth: true
                visible: root.folderItem && root.openItemSubmenu === "sort"
                text: modelData.label
                icon.name: modelData.icon
                marked: !!root.folderContainer && root.folderContainer.sortMode === modelData.mode
                onClicked: root.folderSortRequested(modelData.mode)
                Component.onCompleted: if (modelData.mode === "name") root.folderSortNameAction = folderSortOption
            }
        }
        Repeater {
            model: [
                {mode: "grid", label: qsTr("Grid"), icon: "view-grid"},
                {mode: "list", label: qsTr("List"), icon: "view-list-icons"},
                {mode: "detail", label: qsTr("Detail"), icon: "view-list-details"},
                {mode: "fan", label: qsTr("Fan"), icon: "view-list-icons"}
            ]
            delegate: PunchiDockContextAction {
                pointerEmphasis: root.pointerEmphasis
                motionEnabled: root.motionEnabled
                textShadow: root.textShadow
                id: folderLayoutOption
                required property var modelData
                objectName: root.recentContainer
                    ? "recentLayout-" + modelData.mode : "folderLayout-" + modelData.mode
                Layout.fillWidth: true
                visible: (root.folderItem || root.recentContainer)
                    && root.openItemSubmenu === "view"
                enabled: modelData.mode !== "fan" || root.fanAvailable
                text: modelData.label
                icon.name: modelData.icon
                marked: root.recentContainer
                    ? root.recentContainerLayout === modelData.mode
                    : !!root.folderContainer && root.folderLayout === modelData.mode
                onClicked: {
                    if (root.recentContainer) root.recentLayoutRequested(modelData.mode)
                    else root.folderLayoutRequested(modelData.mode)
                }
                Component.onCompleted: {
                    if (modelData.mode === "grid") root.recentLayoutFirstAction = folderLayoutOption
                }
            }
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "openFolderAction"
            Layout.fillWidth: true
            visible: root.folderItem
            text: root.folderContainer && root.folderContainer.title.length > 0
                ? qsTr("Open “%1”").arg(root.folderContainer.title) : qsTr("Open Downloads")
            icon.name: "document-open-folder"
            onClicked: root.openFolderRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: openTrashAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "openTrashAction"
            Layout.fillWidth: true
            visible: root.trashItem
            text: qsTr("Open")
            icon.name: "document-open"
            onClicked: root.openTrashRequested()
        }
        PunchiDockContextSeparator { visible: root.trashItem; Layout.fillWidth: true }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: emptyTrashAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "emptyTrashAction"
            Layout.fillWidth: true
            visible: root.trashItem
            enabled: root.canEmptyTrash
            text: qsTr("Empty Trash")
            icon.name: "edit-delete"
            onClicked: root.emptyTrashRequested()
        }
        PunchiDockContextMedia {
            pointerEmphasis: root.pointerEmphasis
            id: mediaContent
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "dockContextMedia"
            Layout.fillWidth: true
            media: root.media
            visible: available
            onCommandRequested: function(command) { root.mediaCommandRequested(command) }
        }
        PunchiDockContextPlaces {
            pointerEmphasis: root.pointerEmphasis
            id: placesContent
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            Layout.fillWidth: true
            places: root.places
            visible: root.usesPlaces
            onOpenRequested: function(resource) { root.placeRequested(resource) }
            onMoreRequested: root.morePlacesRequested()
            onGroupRequested: function(group) { root.placesGroupRequested(group) }
            onBackRequested: root.placesBackRequested()
        }
        PunchiDockContextRecentFiles {
            pointerEmphasis: root.pointerEmphasis
            id: recentContent
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            Layout.fillWidth: true
            documents: root.recentDocuments
            visible: !root.usesPlaces && count > 0
            onOpenRequested: function(resource) { root.recentRequested(resource) }
            onForgetRequested: root.forgetRecentRequested()
        }
        PunchiDockContextSectionHeader {
            textShadow: root.textShadow
            visible: recentContent.visible || placesContent.visible
            text: qsTr("Actions")
            Layout.fillWidth: true
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(6, root.actions.length) * configureAction.implicitHeight
            visible: root.actions.length > 0
            clip: true
            ScrollBar.vertical: PunchiPopupScrollBar { motionEnabled: root.motionEnabled }
            ListView {
                model: root.actions
                boundsBehavior: Flickable.StopAtBounds
                delegate: PunchiDockContextAction {
                    pointerEmphasis: root.pointerEmphasis
                    id: desktopAction
                    motionEnabled: root.motionEnabled
                    textShadow: root.textShadow
                    required property var modelData
                    objectName: "desktopAction-" + modelData.actionId
                    width: ListView.view.width
                    height: implicitHeight
                    text: modelData.name
                    icon.name: modelData.icon || "system-run"
                    onClicked: root.actionRequested(modelData.actionId)
                }
            }
        }
        PunchiDockContextWindowActions {
            pointerEmphasis: root.pointerEmphasis
            id: windowActionsContent
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "dockWindowActions"
            Layout.fillWidth: true
            windowActions: root.windowActions
            virtualDesktops: root.virtualDesktops
            visible: !!root.windowActions.available
            onActionRequested: function(action, virtualDesktop) { root.windowActionRequested(action, virtualDesktop) }
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: newWindowAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "openNewWindowAction"
            Layout.fillWidth: true
            visible: root.canLaunchNewWindow
            text: qsTr("Open New Window")
            icon.name: "window-new"
            onClicked: root.newWindowRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: pinAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "pinDockAction"
            Layout.fillWidth: true
            visible: root.canPin && !root.pinned && !root.trashItem && !root.dockBackground
            text: qsTr("Pin to Dock")
            icon.name: "window-pin"
            onClicked: root.pinRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: unpinAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "unpinDockAction"
            Layout.fillWidth: true
            visible: root.pinned && !root.trashItem
            text: qsTr("Unpin from Dock")
            icon.name: "window-unpin"
            onClicked: root.unpinRequested()
        }
        // Only divides rows that really exist above it; a leading separator would
        // sit alone under the surface border on the dock background menu.
        PunchiDockContextSeparator {
            objectName: "contextActionsSeparator"
            visible: !root.trashItem && !root.menuLeader && (root.actions.length > 0
                || root.canLaunchNewWindow || root.canPin || root.pinned
                || recentContent.visible || placesContent.visible)
            Layout.fillWidth: true
        }
        PunchiDockContextSectionHeader {
            textShadow: root.textShadow
            visible: !root.trashItem && root.dockBackground
            text: qsTr("Dock")
            Layout.fillWidth: true
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: dockAutoHideAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "dockAutoHideAction"
            Layout.fillWidth: true
            visible: !root.trashItem && root.dockBackground && !!root.settings
            text: qsTr("Automatically Hide Dock")
            icon.name: "visibility-hidden"
            marked: !!root.settings && root.settings.panelMode === "autohide"
            onClicked: root.autoHideRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "dockMagnificationAction"
            Layout.fillWidth: true
            visible: !root.trashItem && root.dockBackground && !!root.settings
            text: qsTr("Magnification")
            icon.name: "zoom-in"
            marked: !!root.settings && root.settings.magnificationEnabled
            onClicked: root.magnificationRequested()
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: dockPositionSubmenu
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "dockPositionSubmenu"
            Layout.fillWidth: true
            visible: !root.trashItem && root.dockBackground && !!root.settings
            text: qsTr("Position on Screen")
            icon.name: "transform-move"
            submenu: true
            onClicked: root.openDockSubmenu = root.openDockSubmenu === "position" ? "" : "position"
        }
        Repeater {
            model: [
                {edge: "left", label: qsTr("Left")},
                {edge: "bottom", label: qsTr("Bottom")},
                {edge: "right", label: qsTr("Right")}
            ]
            delegate: PunchiDockContextAction {
                pointerEmphasis: root.pointerEmphasis
                motionEnabled: root.motionEnabled
                textShadow: root.textShadow
                required property var modelData
                objectName: "dockPosition-" + modelData.edge
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit
                visible: !root.trashItem && root.dockBackground && !!root.settings && root.openDockSubmenu === "position"
                text: modelData.label
                marked: !!root.settings && root.settings.dockEdge === modelData.edge
                onClicked: root.dockEdgeRequested(modelData.edge)
            }
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: minimizeEffectSubmenu
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "minimizeEffectSubmenu"
            Layout.fillWidth: true
            visible: !root.trashItem && root.dockBackground && !!root.minimizeEffectController && root.minimizeEffectController.available
            text: qsTr("Minimize Windows Using")
            icon.name: "window-minimize"
            submenu: true
            onClicked: root.openDockSubmenu = root.openDockSubmenu === "minimize" ? "" : "minimize"
        }
        Repeater {
            model: [
                {effect: "none", label: qsTr("No Effect"), available: true},
                {effect: "squash", label: qsTr("Squash"), available: !!root.minimizeEffectController && root.minimizeEffectController.squashAvailable},
                {effect: "magiclamp", label: qsTr("Magic Lamp"), available: !!root.minimizeEffectController && root.minimizeEffectController.magicLampAvailable},
                {effect: "other", label: qsTr("Other"), available: !!root.minimizeEffectController && root.minimizeEffectController.effect === "other"}
            ]
            delegate: PunchiDockContextAction {
                pointerEmphasis: root.pointerEmphasis
                motionEnabled: root.motionEnabled
                textShadow: root.textShadow
                required property var modelData
                objectName: "minimizeEffect-" + modelData.effect
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit
                visible: !root.trashItem && root.dockBackground && root.openDockSubmenu === "minimize"
                    && !!root.minimizeEffectController && modelData.available
                enabled: modelData.effect !== "other"
                text: modelData.label
                marked: !!root.minimizeEffectController && root.minimizeEffectController.effect === modelData.effect
                onClicked: root.minimizeEffectRequested(modelData.effect)
            }
        }
        PunchiDockContextAction {
            pointerEmphasis: root.pointerEmphasis
            id: configureAction
            motionEnabled: root.motionEnabled
            textShadow: root.textShadow
            objectName: "configureDockAction"
            Layout.fillWidth: true
            visible: !root.trashItem && !root.menuLeader
            text: qsTr("Configure Dock")
            icon.name: "preferences-system"
            onClicked: root.settingsRequested()
        }
    }
}
