// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/topbar"

TestCase {
    id: test
    name: "PunchiNotificationHistoryContent"
    when: windowShown
    visible: true
    width: 480
    height: 640

    Component {
        id: historyFixture
        PunchiNotificationHistoryContent {
            width: 336
        }
    }

    function makeEntries(count, baseMs) {
        const list = []
        for (let i = 0; i < count; ++i) {
            list.push({
                id: i + 1,
                appName: i === 0 ? "setroubleshoot" : "App " + (i + 1),
                appIcon: i === 0 ? "file:///usr/share/icons/hicolor/scalable/apps/setroubleshoot_icon.svg" : "",
                appIconIsFile: i === 0,
                summary: "Summary " + (i + 1),
                body: "Body line " + (i + 1),
                createdMs: baseMs - i * 120000
            })
        }
        return list
    }

    function test_emptyAndTimerLifecycle() {
        const view = createTemporaryObject(historyFixture, test, {
            active: false,
            entries: [],
            maxListHeight: 240
        })
        verify(view !== null)
        const empty = findChild(view, "notificationHistoryEmpty")
        const clearBtn = findChild(view, "notificationHistoryClearAll")
        const list = findChild(view, "notificationHistoryList")
        verify(empty !== null && clearBtn !== null && list !== null)
        compare(empty.visible, true)
        compare(clearBtn.visible, false)
        compare(list.visible, false)
        compare(view.timerRunning, false)

        // Timer stays off while inactive even with entries.
        const now = 1700000000000
        view.nowMs = now
        view.entries = makeEntries(2, now)
        compare(empty.visible, false)
        compare(clearBtn.visible, true)
        compare(list.visible, true)
        compare(view.timerRunning, false)

        // Timer starts strictly when active and non-empty.
        view.active = true
        compare(view.timerRunning, true)
        view.active = false
        compare(view.timerRunning, false)
    }

    function test_iconsRelativeTimeAndSignals() {
        const now = 1700000000000
        const view = createTemporaryObject(historyFixture, test, {
            active: true,
            nowMs: now,
            maxListHeight: 320,
            entries: [
                {
                    id: 10,
                    appName: "setroubleshoot",
                    appIcon: "file:///usr/share/icons/hicolor/scalable/apps/setroubleshoot_icon.svg",
                    appIconIsFile: true,
                    summary: "SELinux Alert",
                    body: "AVC denial",
                    createdMs: now - 15000
                },
                {
                    id: 11,
                    appName: "Notify",
                    appIcon: "",
                    appIconIsFile: false,
                    summary: "Two minutes",
                    body: "Details",
                    createdMs: now - 125000
                },
                {
                    id: 12,
                    appName: "Clock",
                    appIcon: "",
                    appIconIsFile: false,
                    summary: "Two hours",
                    body: "",
                    createdMs: now - 7200000
                }
            ]
        })
        verify(view !== null)
        waitForRendering(view)

        const fileIcon = findChild(view, "notificationHistoryIcon-10")
        const fallbackIcon = findChild(view, "notificationHistoryIcon-11")
        verify(fileIcon !== null && fallbackIcon !== null)
        compare(fileIcon.isMask, false)
        compare(fallbackIcon.isMask, true)

        compare(findChild(view, "notificationHistoryTime-10").text, "Just now")
        compare(findChild(view, "notificationHistoryTime-11").text, "2 min ago")
        compare(findChild(view, "notificationHistoryTime-12").text, "2 h ago")

        const removeSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "removeRequested" }', test)
        removeSpy.target = view
        const clearSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "clearAllRequested" }', test)
        clearSpy.target = view

        findChild(view, "notificationHistoryDismiss-11").clicked()
        compare(removeSpy.count, 1)
        compare(removeSpy.signalArguments[0][0], 11)

        findChild(view, "notificationHistoryClearAll").clicked()
        compare(clearSpy.count, 1)
    }

    function test_responsiveHeightClampingWithFiftyEntries() {
        const now = 1700000000000
        const view = createTemporaryObject(historyFixture, test, {
            active: true,
            nowMs: now,
            maxListHeight: 160,
            entries: makeEntries(50, now)
        })
        verify(view !== null)
        waitForRendering(view)
        compare(view.itemCount, 50)
        verify(view.listHeight <= 160 + 1, "Expected listHeight <= maxListHeight: " + view.listHeight)
        const scrollBar = findChild(view, "notificationHistoryScrollBar")
        verify(scrollBar !== null)
        compare(scrollBar.needed, true)

        // Larger display allowance lets the list grow without exceeding cap.
        view.maxListHeight = 360
        waitForRendering(view)
        verify(view.listHeight > 160)
        verify(view.listHeight <= 360 + 1, "Expected listHeight <= 360: " + view.listHeight)
    }
}
