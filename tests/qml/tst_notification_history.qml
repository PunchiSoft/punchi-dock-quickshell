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

    function test_scrollAnchorPreservedOnEditAndDeletion() {
        const now = 1700000000000
        let entries = makeEntries(50, now)
        const view = createTemporaryObject(historyFixture, test, {
            active: true,
            nowMs: now,
            maxListHeight: 240,
            entries: entries
        })
        verify(view !== null)
        waitForRendering(view)

        const list = findChild(view, "notificationHistoryList")
        verify(list !== null)
        list.forceLayout()
        verify(list.contentHeight > 1000, "Expected tall list, got " + list.contentHeight)
        list.contentY = 800
        waitForRendering(view)
        const beforeY = list.contentY
        verify(Math.abs(beforeY - 800) <= 1, "Expected contentY near 800, got " + beforeY)

        const anchorIdx = list.indexAt(Math.max(1, list.width * 0.5), list.contentY + list.spacing + 1)
        verify(anchorIdx > 1, "Expected scrolled anchor index > 1, got " + anchorIdx)
        const anchorId = entries[anchorIdx].id
        const anchorItemBefore = list.itemAtIndex(anchorIdx)
        verify(anchorItemBefore !== null)
        const anchorOffsetBefore = anchorItemBefore.y - list.contentY

        // 1. Editing an entry below keeps contentY unchanged.
        const edited = entries.slice()
        const editIndex = Math.min(edited.length - 1, Math.max(34, anchorIdx + 5))
        edited[editIndex] = Object.assign({}, edited[editIndex], {
            body: "Updated body line"
        })
        view.entries = edited
        waitForRendering(view)
        verify(Math.abs(list.contentY - beforeY) <= 1,
            "Edit moved contentY from " + beforeY + " to " + list.contentY)

        // 2. Deleting a row above keeps the anchor item at the same viewport offset.
        const removedAbove = edited.slice(1)
        const expectedNeighborId = removedAbove[anchorIdx - 1].id
        compare(expectedNeighborId, anchorId)
        view.entries = removedAbove
        waitForRendering(view)
        list.forceLayout()
        const anchorItemAfter = list.itemAtIndex(anchorIdx - 1)
        verify(anchorItemAfter !== null)
        const anchorOffsetAfter = anchorItemAfter.y - list.contentY
        verify(Math.abs(anchorOffsetAfter - anchorOffsetBefore) <= 2,
            "Anchor shifted from " + anchorOffsetBefore + " to " + anchorOffsetAfter)

        // 3. Deleting the anchor row selects its neighbor cleanly without jumping to top.
        const neighborId = removedAbove[anchorIdx].id
        const withoutAnchor = removedAbove.filter(row => row.id !== anchorId)
        view.entries = withoutAnchor
        waitForRendering(view)
        list.forceLayout()
        verify(list.contentY > 100, "Deleting anchor reset scroll to " + list.contentY)
        const newTopIdx = list.indexAt(Math.max(1, list.width * 0.5), list.contentY + list.spacing + 1)
        verify(newTopIdx >= 0)
        compare(withoutAnchor[newTopIdx].id, neighborId)

        // 4. Closing stops the relative timestamp timer.
        view.active = false
        compare(view.timerRunning, false)
    }
}
