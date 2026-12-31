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

        const clearButton = findChild(view, "notificationHistoryClearAll")
        const clearTooltip = findChild(view, "notificationHistoryClearAllTooltip")
        verify(clearButton !== null && clearTooltip !== null)
        compare(clearButton.icon.name, "edit-clear-all-symbolic")
        compare(clearButton.Accessible.name, "Clear all")
        compare(clearTooltip.text, "Clear all")
        clearButton.clicked()
        compare(clearSpy.count, 1)
    }

    function test_clickableCardsKeyboardAndLiveUpdates() {
        const now = 1700000000000
        const view = createTemporaryObject(historyFixture, test, {
            active: true,
            nowMs: now,
            maxListHeight: 360,
            entries: [
                {
                    id: 50,
                    appName: "ChatGPT",
                    appIcon: "chatgpt",
                    appIconIsFile: false,
                    desktopEntry: "chatgpt",
                    hasDefaultAction: true,
                    isLive: true,
                    summary: "Live message",
                    body: "Open exact thread",
                    createdMs: now - 5000
                },
                {
                    id: 51,
                    appName: "Firefox",
                    appIcon: "firefox",
                    appIconIsFile: false,
                    desktopEntry: "org.mozilla.firefox",
                    hasDefaultAction: true,
                    isLive: false,
                    summary: "Expired message",
                    body: "Focus app window",
                    createdMs: now - 120000
                },
                {
                    id: 52,
                    appName: "Plain",
                    appIcon: "",
                    appIconIsFile: false,
                    desktopEntry: "",
                    hasDefaultAction: false,
                    isLive: false,
                    summary: "Inert",
                    body: "No target",
                    createdMs: now - 240000
                }
            ]
        })
        verify(view !== null)
        waitForRendering(view)

        const activateSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "activateRequested" }', test)
        activateSpy.target = view
        const removeSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "removeRequested" }', test)
        removeSpy.target = view

        const liveCard = findChild(view, "notificationHistoryRow-50")
        const liveClick = findChild(view, "notificationHistoryClick-50")
        const expiredCard = findChild(view, "notificationHistoryRow-51")
        const expiredClick = findChild(view, "notificationHistoryClick-51")
        const inertClick = findChild(view, "notificationHistoryClick-52")
        verify(liveCard !== null && liveClick !== null && expiredCard !== null && expiredClick !== null && inertClick !== null)

        compare(liveClick.enabled, true)
        compare(liveClick.cursorShape, Qt.PointingHandCursor)
        compare(expiredClick.enabled, true)
        compare(expiredClick.cursorShape, Qt.PointingHandCursor)
        compare(inertClick.enabled, false)
        compare(inertClick.cursorShape, Qt.ArrowCursor)

        // Clicking live card with default action requests invokeDefault=true.
        mouseClick(liveClick, liveClick.width / 2, liveClick.height / 2)
        compare(activateSpy.count, 1)
        compare(activateSpy.signalArguments[0][0], 50)
        compare(activateSpy.signalArguments[0][1], "chatgpt")
        compare(activateSpy.signalArguments[0][2], true)
        compare(activateSpy.signalArguments[0][3], true)
        compare(activateSpy.signalArguments[0][4], "ChatGPT")

        // Clicking expired card falls back to app activation (invokeDefault=false).
        mouseClick(expiredClick, expiredClick.width / 2, expiredClick.height / 2)
        compare(activateSpy.count, 2)
        compare(activateSpy.signalArguments[1][0], 51)
        compare(activateSpy.signalArguments[1][1], "org.mozilla.firefox")
        compare(activateSpy.signalArguments[1][2], false)
        compare(activateSpy.signalArguments[1][3], false)

        // Clicking dismiss X never triggers activateRequested.
        findChild(view, "notificationHistoryDismiss-51").clicked()
        compare(removeSpy.count, 1)
        compare(activateSpy.count, 2)

        // Keyboard Return / Space activates a focused actionable card.
        liveCard.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(liveCard, "activeFocus", true)
        keyClick(Qt.Key_Return)
        compare(activateSpy.count, 3)
        keyClick(Qt.Key_Space)
        compare(activateSpy.count, 4)

        // Incremental update flipping isLive to false updates invokeDefaultOnActivate.
        view.entries = [
            {
                id: 50,
                appName: "ChatGPT",
                appIcon: "chatgpt",
                appIconIsFile: false,
                desktopEntry: "chatgpt",
                hasDefaultAction: true,
                isLive: false,
                summary: "Live message",
                body: "Open exact thread",
                createdMs: now - 5000
            },
            view.entries[1],
            view.entries[2]
        ]
        waitForRendering(view)
        mouseClick(liveClick, liveClick.width / 2, liveClick.height / 2)
        compare(activateSpy.count, 5)
        compare(activateSpy.signalArguments[4][2], false)
        compare(activateSpy.signalArguments[4][3], false)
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

    function test_borderlessCardsMonogramFallbackAndHoverDismiss() {
        const now = 1700000000000
        const view = createTemporaryObject(historyFixture, test, {
            active: true,
            reducedMotion: true,
            nowMs: now,
            maxListHeight: 360,
            entries: [
                {
                    id: 70,
                    appName: "ChatGPT",
                    appIcon: "",
                    appIconIsFile: false,
                    desktopEntry: "chatgpt",
                    hasDefaultAction: true,
                    isLive: true,
                    summary: "Dotty",
                    body: "Line 1\nLine 2\nLine 3\nLine 4\nLine 5",
                    createdMs: now - 5000
                },
                {
                    id: 71,
                    appName: "🚀 Launch",
                    appIcon: "",
                    appIconIsFile: false,
                    desktopEntry: "",
                    hasDefaultAction: false,
                    isLive: false,
                    summary: "Emoji app",
                    body: "Falls back to bell",
                    createdMs: now - 60000
                }
            ]
        })
        verify(view !== null)
        waitForRendering(view)

        const chatRow = findChild(view, "notificationHistoryRow-70")
        const chatIcon = findChild(view, "notificationHistoryIcon-70")
        const chatMono = findChild(view, "notificationHistoryIcon-70-monogram")
        const chatBody = findChild(view, "notificationHistoryBody-70")
        const chatDismiss = findChild(view, "notificationHistoryDismiss-70")
        const emojiIcon = findChild(view, "notificationHistoryIcon-71")
        const emojiMono = findChild(view, "notificationHistoryIcon-71-monogram")
        verify(chatRow !== null && chatIcon !== null && chatMono !== null
            && chatBody !== null && chatDismiss !== null
            && emojiIcon !== null && emojiMono !== null)

        // Borderless resting card, 32 px monogram for ChatGPT, bell for emoji app.
        compare(chatRow.border.width, 0)
        compare(chatMono.visible, true)
        compare(chatIcon.visible, false)
        compare(chatIcon.isMask, true)
        compare(emojiMono.visible, false)
        compare(emojiIcon.visible, true)
        compare(chatBody.maximumLineCount, 4)

        // Close X stays hidden and disabled at rest, then reveals on keyboard focus.
        compare(chatDismiss.opacity, 0)
        compare(chatDismiss.enabled, false)
        chatRow.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(chatRow, "activeFocus", true)
        compare(chatRow.border.width, 2)
        compare(chatDismiss.opacity, 1)
        compare(chatDismiss.enabled, true)

        // Critical urgency shows an inset 4 px leading-edge bar; normal rows stay clean.
        const normalBar = findChild(view, "notificationHistoryCriticalBar-70")
        verify(normalBar !== null)
        compare(normalBar.visible, false)
        view.entries = [
            {
                id: 70,
                appName: "ChatGPT",
                appIcon: "",
                appIconIsFile: false,
                desktopEntry: "chatgpt",
                hasDefaultAction: true,
                isLive: true,
                summary: "Dotty",
                body: "Critical alert",
                urgency: 2,
                createdMs: now - 5000
            },
            view.entries[1]
        ]
        waitForRendering(view)
        compare(normalBar.visible, true)
        compare(normalBar.width, 4)
        verify(normalBar.y >= chatRow.radius - 1, "Critical bar overlaps rounded corner")
        verify(chatRow.Accessible.name.indexOf("Critical") >= 0)
    }
}
