// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../../services"
import "../../modules/topbar"

TestCase {
    id: test
    name: "TopBarMenu"
    when: windowShown
    visible: true
    width: 420
    height: 800

    QtObject {
        id: sessionProvider
        property bool ready: true
        property bool canSuspend: true
        property bool canLock: true
        property bool canReboot: true
        property bool canShutdown: true
        property bool canLogout: true
        property var calls: []
        function suspend() { calls.push("suspend"); return true }
        function lock() { calls.push("lock"); return true }
        function requestReboot() { calls.push("reboot"); return true }
        function requestShutdown() { calls.push("shutdown"); return true }
        function requestLogout() { calls.push("logout"); return true }
    }
    PunchiSessionActionService { id: sessionService; provider: sessionProvider }
    QtObject {
        id: updateNotice
        property bool enabled: true
        property bool available: true
        property string targetDesktopId: "org.kde.discover"
        property int count: 3
        property int securityCount: 1
        property bool updating: false
    }
    QtObject {
        id: recentModel
        property bool available: true
        readonly property int count: documents.count
        readonly property ListModel documents: ListModel {
            ListElement { resource: "/tmp/alpha.txt"; name: "Alpha"; iconName: "text-plain" }
            ListElement { resource: "/tmp/beta.pdf"; name: "Beta"; iconName: "application-pdf" }
        }
    }
    Component { id: spyComponent; SignalSpy {} }
    Component { id: filesFixture; ListModel {} }
    Component {
        id: menuFixture
        PunchiTopBarMenuContent { width: 320 }
    }
    function buildMenu() {
        const menu = createTemporaryObject(menuFixture, test)
        menu.recent = recentModel
        menu.session = sessionService
        menu.updateNotice = updateNotice
        return menu
    }

    function test_discoverShowsSharedUpdateStateAndNativeAction(): void {
        updateNotice.enabled = true
        updateNotice.available = true
        updateNotice.count = 3
        updateNotice.securityCount = 1
        updateNotice.updating = false
        const menu = buildMenu()
        const discover = findChild(menu, "topBarDiscover")
        const badge = findChild(discover, "launcher-update-badge")
        verify(discover !== null && badge !== null)
        compare(discover.Accessible.name, "Discover, 3 updates, including security updates")
        compare(badge.count, 3)
        compare(badge.securityCount, 1)
        verify(findChild(menu, "topBarDiscoverUpdates") === null)
        verify(findChild(menu, "topBarApplications") === null)
        updateNotice.updating = true
        compare(discover.Accessible.name, "Discover, Installing updates")
        compare(badge.applying, true)
        updateNotice.updating = false
        updateNotice.count = 0
        updateNotice.securityCount = 0
        compare(discover.Accessible.name, "Discover")
        updateNotice.enabled = false
        updateNotice.count = 7
        compare(discover.Accessible.name, "Discover")
        updateNotice.enabled = true
        updateNotice.available = false
        compare(discover.Accessible.name, "Discover")
        const discoverSpy = createTemporaryObject(spyComponent, test)
        discoverSpy.target = menu
        discoverSpy.signalName = "discoverRequested"
        discover.clicked()
        compare(discoverSpy.count, 1)
    }
    function textLabelIn(item) {
        const children = item.children || []
        for (let index = 0; index < children.length; ++index) {
            const child = children[index]
            if (typeof child.text === "string" && child.text.length > 0
                    && child.contentWidth !== undefined)
                return child
            const nested = textLabelIn(child)
            if (nested) return nested
        }
        return null
    }

    function test_discoverBadgeCentersOnTheRowContent(): void {
        updateNotice.enabled = true
        updateNotice.available = true
        updateNotice.count = 65
        updateNotice.securityCount = 0
        updateNotice.updating = false
        const menu = buildMenu()
        const discover = findChild(menu, "topBarDiscover")
        const host = findChild(discover, "topBarDiscoverBadgeHost")
        const badge = findChild(discover, "launcher-update-badge")
        verify(discover !== null && host !== null && badge !== null)
        // The installed KDE style uses asymmetric delegate padding and insets;
        // reproduce its measured 10/4 split so the control centre and the
        // content centre differ. The overlay must follow the content.
        discover.topPadding = 10
        discover.bottomPadding = 4
        wait(50)
        const content = discover.contentItem
        verify(content !== null)
        compare(host.y + host.height / 2, content.y + content.height / 2)
        compare(badge.x + badge.width / 2, host.width / 2)
        const label = textLabelIn(content)
        verify(label !== null)
        verify(label.mapToItem(discover, label.contentWidth, 0).x <= host.x)
        // Counts 65 and 99+, the hidden rest state and the applying glyph all
        // keep the same centred overlay.
        const states = [
            {count: 65, updating: false, text: "65"},
            {count: 150, updating: false, text: "99+"},
            {count: 0, updating: false, text: "0"},
            {count: 65, updating: true, text: "65"}
        ]
        for (const state of states) {
            updateNotice.count = state.count
            updateNotice.updating = state.updating
            wait(50)
            compare(badge.label, state.text, JSON.stringify(state))
            compare(badge.visible, state.count > 0 || state.updating,
                JSON.stringify({count: state.count, updating: state.updating}))
            compare(host.y + host.height / 2, content.y + content.height / 2)
            const glyph = findChild(badge, "launcher-update-badge-glyph")
            verify(glyph !== null)
            compare(glyph.visible, state.updating)
            if (state.updating) {
                compare(glyph.x + glyph.width / 2, badge.width / 2)
                compare(glyph.y + glyph.height / 2, badge.height / 2)
            }
        }
        // Returning to symmetric padding keeps the same content centre, so the
        // alignment is not a fixed offset.
        discover.topPadding = 6
        discover.bottomPadding = 6
        wait(50)
        compare(host.y + host.height / 2, content.y + content.height / 2)
    }

    function test_rowsExposeEveryAccessAndSessionIntent(): void {
        const menu = buildMenu()
        verify(menu !== null)
        const about = findChild(menu, "topBarAbout")
        const systemSettings = findChild(menu, "topBarSystemSettings")
        const discover = findChild(menu, "topBarDiscover")
        const recentItems = findChild(menu, "topBarRecentItems")
        const systemMonitor = findChild(menu, "topBarSystemMonitor")
        const dockSettings = findChild(menu, "topBarDockSettings")
        verify(about !== null && systemSettings !== null && discover !== null
            && recentItems !== null && systemMonitor !== null && dockSettings !== null)
        verify(about.y < systemSettings.y && systemSettings.y < discover.y
            && discover.y < recentItems.y && recentItems.y < systemMonitor.y
            && systemMonitor.y < dockSettings.y)
        verify(findChild(menu, "topBarSuspend").y < findChild(menu, "topBarRestart").y
            && findChild(menu, "topBarRestart").y < findChild(menu, "topBarShutdown").y)
        verify(findChild(menu, "topBarShutdown").y < findChild(menu, "topBarLock").y
            && findChild(menu, "topBarLock").y < findChild(menu, "topBarLogout").y)
        const logout = findChild(menu, "topBarLogout")
        const logoutLabel = findChild(menu, "topBarLogoutLabel")
        const logoutShortcut = findChild(menu, "topBarLogoutShortcut")
        const lockShortcut = findChild(menu, "topBarLockShortcut")
        const monitorShortcut = findChild(menu, "topBarSystemMonitorShortcut")
        verify(logoutShortcut !== null && !logoutShortcut.visible)
        verify(lockShortcut !== null && !lockShortcut.visible)
        verify(monitorShortcut !== null && !monitorShortcut.visible)
        menu.shortcutHints = {
            systemMonitor: "Meta+Escape",
            suspend: "Suspender",
            lock: "Meta+L",
            logout: "Control+Alt+Suprimir"
        }
        waitForRendering(menu)
        compare(monitorShortcut.text, "Meta+Escape")
        compare(monitorShortcut.shortcutTokens.map(t => t.label), ["Meta", "Esc"])
        verify(monitorShortcut.visible)
        verify(findChild(menu, "topBarSystemMonitorShortcut-cap-0") !== null)
        verify(findChild(menu, "topBarSystemMonitorShortcut-plus-1").visible)
        verify(findChild(menu, "topBarSystemMonitorShortcut-cap-1") !== null)
        const suspendShortcut = findChild(menu, "topBarSuspendShortcut")
        verify(suspendShortcut !== null && suspendShortcut.visible)
        verify(findChild(menu, "topBarSuspendShortcut-cap-0") !== null)
        compare(suspendShortcut.shortcutTokens[0].kind, "icon")
        compare(suspendShortcut.shortcutTokens[0].iconName, "system-suspend-symbolic")
        // Spanish Qt::Key_Sleep ("Dormir") also maps to the symbolic moon icon.
        menu.shortcutHints = Object.assign({}, menu.shortcutHints, {suspend: "Dormir"})
        waitForRendering(menu)
        compare(suspendShortcut.shortcutTokens[0].kind, "icon")
        compare(suspendShortcut.shortcutTokens[0].iconName, "system-suspend-symbolic")
        compare(lockShortcut.text, "Meta+L")
        verify(lockShortcut.visible)
        compare(logoutShortcut.text, "Control+Alt+Suprimir")
        verify(logoutShortcut.visible)
        verify(findChild(menu, "topBarLogoutShortcut-cap-2") !== null)
        compare(findChild(menu, "topBarLogout").shortcutTokens.map(t => t.label),
            ["Ctrl", "Alt", "Supr"])
        compare(logout.text, "Log Out…")
        menu.userDisplayName = "Ada"
        compare(logout.text, "Log Out Ada…")
        menu.userDisplayName = "Cristian Alejandro Munoz With A Very Long Display Name"
        waitForRendering(menu)
        verify(logoutLabel !== null && logoutLabel.truncated)
        verify(logoutLabel.x + logoutLabel.width <= logoutShortcut.x)
        verify(logout.width <= menu.primaryContentWidth)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = menu
        spy.signalName = "aboutRequested"
        about.clicked()
        compare(spy.count, 1)
        spy.clear()
        spy.signalName = "systemSettingsRequested"
        systemSettings.clicked()
        compare(spy.count, 1)
        spy.clear()
        spy.signalName = "discoverRequested"
        discover.clicked()
        compare(spy.count, 1)
        spy.clear()
        spy.signalName = "systemMonitorRequested"
        systemMonitor.clicked()
        compare(spy.count, 1)
    }
    function test_menuHeightIsBoundedAndScrollable(): void {
        const menu = buildMenu()
        menu.maximumHeight = 180
        wait(0)
        const flick = findChild(menu, "topBarMenuFlickable")
        verify(flick !== null)
        verify(menu.implicitHeight <= 180)
        verify(flick.contentHeight > flick.height)
        compare(flick.interactive, true)
    }
    function test_recentItemsOpenNavigateAndActivate(): void {
        const menu = buildMenu()
        const recentRow = findChild(menu, "topBarRecentItems")
        verify(recentRow !== null)
        compare(recentRow.enabled, true)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = menu
        spy.signalName = "recentFileRequested"
        recentRow.clicked()
        compare(menu.recentOpen, true)
        const back = findChild(menu, "topBarRecentBack")
        verify(back !== null)
        const alpha = findChild(menu, "topBarRecentEntry-/tmp/alpha.txt")
        verify(alpha !== null)
        alpha.clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "/tmp/alpha.txt")
        menu.closeRecent()
        compare(menu.recentOpen, false)
        recentModel.available = false
        recentRow.clicked()
        verify(menu.recentOpen)
        const empty = findChild(menu, "topBarRecentEmpty")
        compare(empty.text, "File history unavailable")
        menu.recent = {available: true, count: 0, documents: null}
        compare(empty.text, "No recent files")
        recentModel.available = true
    }
    function test_recentFileListShowsAtMostEightRows(): void {
        const files = createTemporaryObject(filesFixture, test)
        for (let i = 0; i < 12; ++i)
            files.append({resource: "/tmp/file-" + i, name: "File " + i, iconName: "text-plain"})
        const menu = buildMenu()
        menu.recent = {available: true, count: files.count, documents: files}
        menu.openRecent()
        const submenu = findChild(menu, "topBarRecentSubmenu")
        const row = findChild(menu, "topBarRecentEntry-/tmp/file-0")
        verify(submenu !== null && row !== null)
        tryVerify(function() { return row.height > 0 && submenu.contentHeight > submenu.height })
        compare(submenu.visibleFileHeight, row.height * 8)
    }
    function test_sessionRowsFollowCapabilitiesAndDispatchOnce(): void {
        const menu = buildMenu()
        const suspend = findChild(menu, "topBarSuspend")
        const reboot = findChild(menu, "topBarRestart")
        const shutdown = findChild(menu, "topBarShutdown")
        const lock = findChild(menu, "topBarLock")
        const logout = findChild(menu, "topBarLogout")
        verify(suspend !== null && reboot !== null && shutdown !== null
            && lock !== null && logout !== null)
        compare(suspend.enabled, true)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = menu
        spy.signalName = "sessionActionRequested"
        suspend.clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "suspend")
        sessionProvider.canReboot = false
        compare(reboot.enabled, false)
        sessionProvider.ready = false
        compare(lock.enabled, false)
        compare(logout.enabled, false)
        // The service revalidates and dispatches exactly once.
        sessionProvider.ready = true
        sessionProvider.canSuspend = true
        compare(sessionService.request("suspend"), true)
        compare(sessionProvider.calls.length, 1)
        compare(sessionProvider.calls[0], "suspend")
    }
}
