// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../components"

// Compact Punchi menu. Access rows dispatch fixed intents, Recent Items is an
// a submenu backed by the shared KDE history, and session rows expose only
// capabilities reported by KDE's SessionManagement adapter.
ColumnLayout {
    id: root
    objectName: "topBarMenuContent"
    property var recent: null
    property var session: null
    property var updateNotice: null
    property var discoverActions: []
    property bool recentOpen: false
    property real maximumHeight: 0
    property real primaryContentWidth: width
    property real sideWidth: 0
    property real sideGap: Kirigami.Units.smallSpacing
    property real menuInset: 0
    property bool sideOnLeft: false
    readonly property bool lateralRecent: recentOpen && sideWidth > 0
    readonly property real primaryContentHeight: flick.visible ? flick.height : recentFlick.height
    readonly property rect recentPanelRect: lateralRecent
        ? Qt.rect(recentFlick.x, recentFlick.y, recentFlick.width, recentFlick.height)
        : Qt.rect(0, 0, 0, 0)
    Layout.fillWidth: true
    spacing: 0
    signal applicationsRequested()
    signal dockSettingsRequested()
    signal aboutRequested()
    signal systemSettingsRequested()
    signal discoverRequested()
    signal systemMonitorRequested()
    signal sessionActionRequested(string action)
    signal recentFileRequested(string resource)
    signal discoverUpdatesRequested()
    readonly property bool discoverUpdatesAvailable: {
        for (const action of root.discoverActions || [])
            if (action && action.actionId === "Updates") return true
        return false
    }
    readonly property string discoverUpdatesLabel: {
        for (const action of root.discoverActions || [])
            if (action && action.actionId === "Updates")
                return String(action.name || qsTr("See Available Updates"))
        return qsTr("See Available Updates")
    }
    readonly property bool updateTarget: root.updateNotice !== null
        && root.updateNotice.available === true && root.updateNotice.enabled === true
        && root.updateNotice.targetDesktopId === "org.kde.discover"
    readonly property int updateCount: root.updateTarget ? root.updateNotice.count : 0
    readonly property int updateSecurityCount: root.updateTarget ? root.updateNotice.securityCount : 0
    readonly property bool updateApplying: root.updateTarget && root.updateNotice.updating === true
    readonly property string updateStatus: root.updateApplying ? qsTr("Installing updates")
        : root.updateCount <= 0 ? ""
        : root.updateSecurityCount > 0
            ? qsTr("%1 updates, including security updates").arg(root.updateCount > 99 ? "99+" : root.updateCount)
            : qsTr("%1 updates").arg(root.updateCount > 99 ? "99+" : root.updateCount)
    function focusFirst(): void {
        if (root.recentOpen) {
            if (recentBack) recentBack.forceActiveFocus(Qt.PopupFocusReason)
        } else {
            applications.forceActiveFocus(Qt.PopupFocusReason)
        }
    }
    function openRecent(): void {
        if (root.recent && typeof root.recent.refreshAvailability === "function")
            root.recent.refreshAvailability()
        root.recentOpen = true
        Qt.callLater(function() { if (root.visible && root.recentOpen) recentBack.forceActiveFocus(Qt.PopupFocusReason) })
    }
    function closeRecent(): void {
        root.recentOpen = false
        Qt.callLater(function() {
            if (root.visible && !root.recentOpen && recentItems.visible)
                recentItems.forceActiveFocus(Qt.PopupFocusReason)
        })
    }
    // Closing the parent popup resets the submenu without scheduling focus to a
    // row that is about to be hidden.
    function resetRecent(): void {
        root.recentOpen = false
    }
    Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(flick.visible ? flick.height : 0,
            recentFlick.visible ? recentFlick.y + recentFlick.height : 0)
        Flickable {
        id: flick
        objectName: "topBarMenuFlickable"
        x: root.lateralRecent && root.sideOnLeft ? root.sideWidth + root.sideGap : 0
        width: root.primaryContentWidth
        height: implicitHeight
        visible: !root.recentOpen || root.lateralRecent
        implicitHeight: root.maximumHeight > 0
            ? Math.min(menuColumn.implicitHeight, root.maximumHeight)
            : menuColumn.implicitHeight
        contentWidth: width
        contentHeight: menuColumn.implicitHeight
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: menuColumn
            width: flick.width
            spacing: 0
    ColumnLayout {
        id: mainRows
        objectName: "topBarMenuMainRows"
        Layout.fillWidth: true
        spacing: 0
        ItemDelegate {
            objectName: "topBarAbout"
            Layout.fillWidth: true
            text: qsTr("About This Computer…")
            icon.name: "help-about"
            Accessible.name: text
            onClicked: root.aboutRequested()
        }
        ItemDelegate {
            objectName: "topBarSystemSettings"
            Layout.fillWidth: true
            text: qsTr("System Settings…")
            icon.name: "preferences-system"
            Accessible.name: text
            onClicked: root.systemSettingsRequested()
        }
        ItemDelegate {
            id: discoverRow
            objectName: "topBarDiscover"
            Layout.fillWidth: true
            text: qsTr("Discover")
            icon.name: "plasmadiscover"
            Accessible.name: root.updateStatus.length > 0
                ? qsTr("Discover, %1").arg(root.updateStatus) : text
            onClicked: root.discoverRequested()
            Item {
                id: discoverBadgeHost
                objectName: "topBarDiscoverBadgeHost"
                parent: discoverRow
                anchors.right: parent.right
                anchors.rightMargin: Kirigami.Units.largeSpacing
                // The KDE style gives ItemDelegate asymmetric padding and
                // insets (10 px above, 4 px below at this size) and paints the
                // highlight with the content, so the control centre sits about
                // 3 px above the icon and label. Centre this overlay on the
                // delegate's content instead of on the full control.
                anchors.verticalCenter: discoverRow.contentItem
                    ? discoverRow.contentItem.verticalCenter : discoverRow.verticalCenter
                width: 24
                height: 24
                PunchiUpdateBadge {
                    anchorX: 12
                    anchorY: 12
                    baseSize: 20
                    baseFontPixelSize: 10
                    maximumScale: 1
                    motionEnabled: false
                    count: root.updateCount
                    securityCount: root.updateSecurityCount
                    applying: root.updateApplying
                }
            }
        }
        ItemDelegate {
            objectName: "topBarDiscoverUpdates"
            Layout.fillWidth: true
            visible: root.discoverUpdatesAvailable
            enabled: root.discoverUpdatesAvailable
            text: root.discoverUpdatesLabel
            icon.name: "system-software-update"
            Accessible.name: text
            onClicked: root.discoverUpdatesRequested()
        }
        ItemDelegate {
            id: applications
            objectName: "topBarApplications"
            Layout.fillWidth: true
            text: qsTr("Applications")
            icon.name: "view-grid"
            Accessible.name: text
            onClicked: root.applicationsRequested()
        }
        ItemDelegate {
            objectName: "topBarDockSettings"
            Layout.fillWidth: true
            text: qsTr("Dock Settings…")
            icon.name: "preferences-system"
            Accessible.name: text
            onClicked: root.dockSettingsRequested()
        }
        MenuSeparator { Layout.fillWidth: true }
        ItemDelegate {
            id: recentItems
            objectName: "topBarRecentItems"
            Layout.fillWidth: true
            text: qsTr("Recent Files")
            icon.name: "document-open-recent"
            Accessible.name: text
            Accessible.description: qsTr("Submenu")
            onClicked: if (root.recentOpen) root.closeRecent(); else root.openRecent()
            Keys.onRightPressed: event => {
                if (!root.sideOnLeft) root.openRecent()
                else event.accepted = false
            }
            Keys.onLeftPressed: event => {
                if (root.sideOnLeft) root.openRecent()
                else event.accepted = false
            }
            Kirigami.Icon {
                anchors.right: parent.right
                anchors.rightMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.small
                height: width
                source: root.sideOnLeft ? "go-previous-symbolic" : "go-next-symbolic"
                Accessible.ignored: true
            }
        }
        ItemDelegate {
            objectName: "topBarSystemMonitor"
            Layout.fillWidth: true
            text: qsTr("System Monitor…")
            icon.name: "utilities-system-monitor"
            Accessible.name: text
            onClicked: root.systemMonitorRequested()
        }
        MenuSeparator { Layout.fillWidth: true }
        ItemDelegate {
            objectName: "topBarSuspend"
            Layout.fillWidth: true
            text: qsTr("Suspend")
            icon.name: "system-suspend"
            Accessible.name: text
            enabled: root.session !== null && root.session.canSuspend === true
            onClicked: root.sessionActionRequested("suspend")
        }
        ItemDelegate {
            objectName: "topBarRestart"
            Layout.fillWidth: true
            text: qsTr("Restart…")
            icon.name: "system-reboot"
            Accessible.name: text
            enabled: root.session !== null && root.session.canReboot === true
            onClicked: root.sessionActionRequested("reboot")
        }
        ItemDelegate {
            objectName: "topBarShutdown"
            Layout.fillWidth: true
            text: qsTr("Shut Down…")
            icon.name: "system-shutdown"
            Accessible.name: text
            enabled: root.session !== null && root.session.canShutdown === true
            onClicked: root.sessionActionRequested("shutdown")
        }
        MenuSeparator { Layout.fillWidth: true }
        ItemDelegate {
            objectName: "topBarLock"
            Layout.fillWidth: true
            text: qsTr("Lock Screen")
            icon.name: "system-lock-screen"
            Accessible.name: text
            enabled: root.session !== null && root.session.canLock === true
            onClicked: root.sessionActionRequested("lock")
        }
        ItemDelegate {
            objectName: "topBarLogout"
            Layout.fillWidth: true
            text: qsTr("Log Out…")
            icon.name: "system-log-out"
            Accessible.name: text
            enabled: root.session !== null && root.session.canLogout === true
            onClicked: root.sessionActionRequested("logout")
        }
    }
        }
        }
        Rectangle {
            x: recentFlick.x
            y: recentFlick.y
            width: recentFlick.width
            height: recentFlick.height
            visible: root.lateralRecent
            color: Kirigami.Theme.backgroundColor
            radius: Kirigami.Units.cornerRadius
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
        }
        Flickable {
            id: recentFlick
            objectName: "topBarRecentSubmenu"
            x: root.lateralRecent ? (root.sideOnLeft ? -root.menuInset
                : root.primaryContentWidth + root.menuInset + root.sideGap) : 0
            y: root.lateralRecent ? Math.max(-root.menuInset,
                Math.min(mainRows.y + recentItems.y - flick.contentY,
                    (root.maximumHeight > 0 ? root.maximumHeight : flick.height) - height)) : 0
            width: root.lateralRecent ? root.sideWidth : root.primaryContentWidth
            readonly property real visibleFileHeight: recentEntries.firstRowHeight * 8
            height: Math.min(contentHeight,
                root.maximumHeight > 0 ? root.maximumHeight : contentHeight,
                visibleFileHeight > 0 ? visibleFileHeight + recentBack.height
                    + recentSeparator.height + root.menuInset * 2 : contentHeight)
            contentWidth: width
            contentHeight: recentRows.implicitHeight + root.menuInset * 2
            visible: root.recentOpen
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Keys.onEscapePressed: root.closeRecent()
            Keys.onLeftPressed: event => {
                if (!root.sideOnLeft) root.closeRecent()
                else event.accepted = false
            }
            Keys.onRightPressed: event => {
                if (root.sideOnLeft) root.closeRecent()
                else event.accepted = false
            }
    ColumnLayout {
        id: recentRows
        objectName: "topBarMenuRecentRows"
        x: root.menuInset
        y: root.menuInset
        width: Math.max(0, recentFlick.width - root.menuInset * 2)
        spacing: 0
        ItemDelegate {
            id: recentBack
            objectName: "topBarRecentBack"
            Layout.fillWidth: true
            text: qsTr("Back to menu")
            icon.name: "go-previous"
            Accessible.name: text
            onClicked: root.closeRecent()
        }
        MenuSeparator { id: recentSeparator; Layout.fillWidth: true }
        Repeater {
            id: recentEntries
            readonly property real firstRowHeight: count > 0 && itemAt(0) ? itemAt(0).height : 0
            model: root.recent && root.recent.available ? root.recent.documents : null
            delegate: ItemDelegate {
                id: recentEntry
                required property string resource
                required property string name
                required property string iconName
                objectName: "topBarRecentEntry-" + recentEntry.resource
                Layout.fillWidth: true
                text: recentEntry.name
                icon.name: recentEntry.iconName
                Accessible.name: text
                onClicked: root.recentFileRequested(recentEntry.resource)
            }
        }
        Label {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            objectName: "topBarRecentEmpty"
            visible: !root.recent || !root.recent.available || root.recent.count === 0
            text: root.recent && root.recent.available
                ? qsTr("No recent files") : qsTr("File history unavailable")
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
        }
    }
        }
    }
}
