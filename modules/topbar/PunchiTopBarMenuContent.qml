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
    property string userDisplayName: ""
    property var shortcutHints: null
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
    signal dockSettingsRequested()
    signal aboutRequested()
    signal systemSettingsRequested()
    signal discoverRequested()
    signal systemMonitorRequested()
    signal sessionActionRequested(string action)
    signal recentFileRequested(string resource)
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
    function focusRecentEntry(): void {
        if (!root.lateralRecent) {
            if (recentBack) recentBack.forceActiveFocus(Qt.PopupFocusReason)
            return
        }
        const firstEntry = recentEntries.count > 0 ? recentEntries.itemAt(0) : null
        if (firstEntry) firstEntry.forceActiveFocus(Qt.PopupFocusReason)
        else recentFlick.forceActiveFocus(Qt.PopupFocusReason)
    }
    function focusFirst(): void {
        if (root.recentOpen) {
            root.focusRecentEntry()
        } else {
            aboutRow.forceActiveFocus(Qt.PopupFocusReason)
        }
    }
    function openRecent(): void {
        if (root.recent && typeof root.recent.refreshAvailability === "function")
            root.recent.refreshAvailability()
        root.recentOpen = true
        Qt.callLater(function() { if (root.visible && root.recentOpen) root.focusRecentEntry() })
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
            id: aboutRow
            objectName: "topBarAbout"
            Layout.fillWidth: true
            text: qsTr("About This Computer…")
            icon.name: "help-about"
            Accessible.name: text
            onClicked: root.aboutRequested()
        }
        MenuSeparator { Layout.fillWidth: true }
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
        PunchiTopBarMenuRow {
            objectName: "topBarSystemMonitor"
            text: qsTr("System Monitor…")
            icon.name: "utilities-system-monitor"
            shortcutObjectName: "topBarSystemMonitorShortcut"
            shortcutText: root.shortcutHints && root.shortcutHints.systemMonitor
                ? String(root.shortcutHints.systemMonitor) : ""
            onClicked: root.systemMonitorRequested()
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
        PunchiTopBarMenuRow {
            objectName: "topBarSuspend"
            text: qsTr("Suspend")
            icon.name: "system-suspend"
            enabled: root.session !== null && root.session.canSuspend === true
            shortcutObjectName: "topBarSuspendShortcut"
            shortcutText: root.shortcutHints && root.shortcutHints.suspend
                ? String(root.shortcutHints.suspend) : ""
            onClicked: root.sessionActionRequested("suspend")
        }
        PunchiTopBarMenuRow {
            objectName: "topBarRestart"
            text: qsTr("Restart…")
            icon.name: "system-reboot"
            enabled: root.session !== null && root.session.canReboot === true
            shortcutObjectName: "topBarRestartShortcut"
            shortcutText: root.shortcutHints && root.shortcutHints.restart
                ? String(root.shortcutHints.restart) : ""
            onClicked: root.sessionActionRequested("reboot")
        }
        PunchiTopBarMenuRow {
            objectName: "topBarShutdown"
            text: qsTr("Shut Down…")
            icon.name: "system-shutdown"
            enabled: root.session !== null && root.session.canShutdown === true
            shortcutObjectName: "topBarShutdownShortcut"
            shortcutText: root.shortcutHints && root.shortcutHints.shutdown
                ? String(root.shortcutHints.shutdown) : ""
            onClicked: root.sessionActionRequested("shutdown")
        }
        MenuSeparator { Layout.fillWidth: true }
        PunchiTopBarMenuRow {
            objectName: "topBarLock"
            text: qsTr("Lock Screen")
            icon.name: "system-lock-screen"
            enabled: root.session !== null && root.session.canLock === true
            shortcutObjectName: "topBarLockShortcut"
            shortcutText: root.shortcutHints && root.shortcutHints.lock
                ? String(root.shortcutHints.lock) : ""
            onClicked: root.sessionActionRequested("lock")
        }
        PunchiTopBarMenuRow {
            objectName: "topBarLogout"
            labelObjectName: "topBarLogoutLabel"
            shortcutObjectName: "topBarLogoutShortcut"
            text: root.userDisplayName.length > 0
                ? qsTr("Log Out %1…").arg(root.userDisplayName)
                : qsTr("Log Out…")
            icon.name: "system-log-out"
            enabled: root.session !== null && root.session.canLogout === true
            shortcutText: root.shortcutHints && root.shortcutHints.logout
                ? String(root.shortcutHints.logout) : ""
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
                visibleFileHeight > 0 ? visibleFileHeight
                    + (!root.lateralRecent ? recentBack.height + recentSeparator.height : 0)
                    + root.menuInset * 2 : contentHeight)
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
            visible: !root.lateralRecent
            Layout.fillWidth: true
            text: qsTr("Back to menu")
            icon.name: "go-previous"
            Accessible.name: text
            onClicked: root.closeRecent()
        }
        MenuSeparator { id: recentSeparator; visible: !root.lateralRecent; Layout.fillWidth: true }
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
