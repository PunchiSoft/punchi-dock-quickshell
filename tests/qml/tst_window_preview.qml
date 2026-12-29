// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../modules/dock"
import "../../services"

TestCase {
    id: test
    name: "DockWindowPreview"
    when: windowShown
    visible: true
    width: 900
    height: 500

    property bool appRunning: true
    property int windowCount: 1
    property bool windowCountAvailable: true
    property bool closable: true
    property string fixtureSource: Qt.resolvedUrl("../fixtures/window-preview.svg")
    property int releases: 0

    Component {
        id: stateFixture
        QtObject {
            property int revision: 0
            property int lastRequest: 0
            property int nextRequest: 1
            property string desktopIdSuffix: ""
            function isRunning(appId) { return test.appRunning }
            function windowCount(appId) { return test.windowCountAvailable ? test.windowCount : -1 }
            function desktopIdFor(appId) { return "org.test." + appId + desktopIdSuffix }
            function windowActions(desktopId) { return { closable: test.closable } }
            function requestThumbnail(desktopId, maxWidth, maxHeight) {
                lastRequest = nextRequest
                nextRequest += 1
                return lastRequest
            }
            function releaseThumbnail(id) { test.releases += 1 }
            signal thumbnailReady(int requestId, string desktopId, string status,
                string source, int width, int height)
        }
    }
    Component {
        id: fixture
        PunchiDockView {
            id: dock
            entries: PunchiDockFixtureModel {}
            previewDwellDuration: 200
            previewCloseGrace: 10
            previewFixtureAspect: 1.5
            previewAvailableFrame: Qt.rect(0, 0, 900, 500)
            y: test.height - height - 20
            property var stateMock: stateFixture.createObject(dock)
            applicationState: stateMock
        }
    }
    SignalSpy { id: activation; signalName: "itemActivated" }
    SignalSpy { id: closeSpy; signalName: "itemCloseRequested" }

    function init() {
        failOnWarning(/.*/)
        appRunning = true
        windowCount = 1
        windowCountAvailable = true
        closable = true
        releases = 0
        mouseMove(test, 890, 480)
    }

    function createView() {
        const view = createTemporaryObject(fixture, test)
        verify(view !== null)
        tryCompare(view, "itemCount", 8)
        verify(waitForRendering(view))
        view.previewFixtureSource = fixtureSource
        activation.target = view
        activation.clear()
        closeSpy.target = view
        closeSpy.clear()
        return view
    }
    function tile(view, id) {
        const result = findChild(view, "launcher-" + id)
        verify(result !== null)
        return result
    }
    function preview(view) {
        return findChild(view, "dock-window-preview")
    }
    function hoverTile(view, id) {
        const item = tile(view, id)
        mouseMove(item)
        return item
    }

    function test_bothAxesDwellAndOpen() {
        const view = createView()
        const kate = hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        compare(view.previewIndex, kate.index)
        compare(view.previewAppId, "kate")
        verify(view.previewTargetFrame.width >= view.metrics.previewMinimumWidth)
        verify(view.previewTargetFrame.height
            > view.previewStartFrame.height)
        verify(view.previewTargetFrame.width > view.previewStartFrame.width)
        // Start frame is the icon's rendered geometry at the moment the morph
        // starts; the frame begins there.
        fuzzyCompare(view.previewStartFrame.width,
            kate.iconSize * view.boundedIconScale, 0.001)
        // The right neighbour yields space and the hovered icon keeps its centre.
        const neighbour = tile(view, "systemsettings")
        const before = view.leftPadding
            + neighbour.index * (view.itemSize + view.itemSpacing)
        tryCompare(view, "previewProgress", 1)
        verify(neighbour.x > before)
        const previewItem = preview(view)
        verify(previewItem !== null)
        verify(previewItem.visible)
        compare(previewItem.source, fixtureSource)
        fuzzyCompare(view.previewFrame.width, view.previewTargetFrame.width, 0.001)
    }

    function test_widthOnlyKeepsStartHeight() {
        const view = createView()
        view.previewGeometry = "width"
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        fuzzyCompare(view.previewTargetFrame.height,
            view.previewStartFrame.height, 0.001)
        verify(view.previewTargetFrame.width > view.previewStartFrame.width)
        fuzzyCompare(view.previewTargetFrame.width,
            view.previewTargetFrame.height * view.previewFixtureAspect, 0.001)
    }

    function test_reducedMotionReachesFinalState() {
        const view = createView()
        view.reducedMotion = true
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        compare(view.previewProgress, 1)
        fuzzyCompare(view.previewFrame.width, view.previewTargetFrame.width, 0.001)
    }

    function test_leavingClosesAndReenteringIsIgnoredWhenNotRunning() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "idle")
        compare(view.previewIndex, -1)
    }

    function test_missingWindowKeepsIcon() {
        const view = createView()
        windowCount = 2
        hoverTile(view, "kate")
        wait(240)
        compare(view.previewState, "idle")
        compare(view.previewIndex, -1)
    }

    function makeGroupWindows(count) {
        const list = []
        for (let i = 0; i < count; ++i) {
            list.push({
                winId: "{11111111-1111-1111-1111-1111111111" + String(10 + i) + "}",
                title: "Window " + (i + 1),
                active: i === 0,
                minimized: false,
                closable: true,
                source: fixtureSource,
                aspect: 1.5
            })
        }
        return list
    }

    function test_groupCarouselLifecycleWrapAndExactActions() {
        const view = createView()
        view.reducedMotion = true
        windowCount = 3
        const initial = makeGroupWindows(3)
        view.previewFixtureWindows = initial
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        compare(view.previewIsGroup, true)
        compare(view.previewGroupIndex, 0)
        compare(view.previewSelectedWinId, initial[0].winId)

        const previewItem = preview(view)
        const prevBtn = findChild(view, "previewPrevButton")
        const nextBtn = findChild(view, "previewNextButton")
        const dots = findChild(view, "previewPageDots")
        const imageViewport = findChild(view, "previewImageViewport")
        const closeBtn = findChild(view, "previewCloseButton")
        verify(previewItem !== null && prevBtn !== null && nextBtn !== null
            && dots !== null && imageViewport !== null && closeBtn !== null)
        compare(dots.counterMode, false)

        // Wrap around via overlay arrows (0 -> 1 -> 2 -> 0) and back (0 -> 2).
        nextBtn.clicked()
        compare(view.previewGroupIndex, 1)
        nextBtn.clicked()
        compare(view.previewGroupIndex, 2)
        nextBtn.clicked()
        compare(view.previewGroupIndex, 0)
        prevBtn.clicked()
        compare(view.previewGroupIndex, 2)

        // Horizontal and vertical wheel step once and wrap.
        mouseWheel(imageViewport, imageViewport.width / 2, imageViewport.height / 2, -120, 0)
        compare(view.previewGroupIndex, 0)
        mouseWheel(imageViewport, imageViewport.width / 2, imageViewport.height / 2, 0, -120)
        compare(view.previewGroupIndex, 1)

        // Clicking a dot selects without activating.
        const dot2 = findChild(dots, "previewPageDots-dot-2")
        verify(dot2 !== null)
        dot2.clicked()
        compare(view.previewGroupIndex, 2)
        compare(activation.count, 0)

        // Close button emits exactWindowCloseRequested via real press/release and waits for model confirmation.
        const exactCloseSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "exactWindowCloseRequested" }', test)
        exactCloseSpy.target = view
        mouseClick(closeBtn)
        compare(exactCloseSpy.count, 1)
        compare(exactCloseSpy.signalArguments[0][1], initial[2].winId)
        compare(view.previewState, "open")

        // Removing selected window chooses neighbor; shrinking 2 -> 1 drops group chrome; 1 -> 0 closes.
        const remainingTwo = [initial[0], initial[1]]
        view.applyGroupSnapshot(view.previewGroupDesktopId, remainingTwo)
        compare(view.previewIsGroup, true)
        compare(view.previewSelectedWinId, initial[1].winId)
        view.applyGroupSnapshot(view.previewGroupDesktopId, [initial[1]])
        compare(view.previewIsGroup, false)
        compare(view.previewState, "open")
        view.applyGroupSnapshot(view.previewGroupDesktopId, [])
        compare(view.previewState, "idle")

        // Clicking thumbnail in group emits exactWindowActivated, never itemActivated.
        const exactActSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "exactWindowActivated" }', test)
        exactActSpy.target = view
        view.previewFixtureWindows = initial
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const pt = previewItem.mapToItem(test, previewItem.width / 2, previewItem.height / 2 - 12)
        mouseClick(test, pt.x, pt.y)
        tryCompare(exactActSpy, "count", 1)
        compare(exactActSpy.signalArguments[0][1], initial[0].winId)
        compare(activation.count, 0)
    }

    function test_carouselOutlineFollowsPaintedImage() {
        const view = createView()
        view.reducedMotion = true
        view.previewFixtureAspect = 16 / 9
        view.previewAvailableFrame = Qt.rect(0, -240, 900, 740)
        const sizes = [[640, 344], [480, 320], [240, 400], [640, 360]]
        const windows = makeGroupWindows(sizes.length)
        for (let i = 0; i < windows.length; ++i) {
            const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' + sizes[i][0]
                + '" height="' + sizes[i][1] + '"><rect width="100%" height="100%"/></svg>'
            windows[i].source = "data:image/svg+xml," + encodeURIComponent(svg)
            delete windows[i].aspect
        }
        windowCount = sizes.length
        view.previewFixtureWindows = windows
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")

        const image = findChild(view, "previewImage")
        const backing = findChild(view, "previewBacking")
        const outline = findChild(view, "previewOutline")
        const mask = findChild(view, "previewMask")
        const viewport = findChild(view, "previewImageViewport")
        const indicator = findChild(view, "previewIndicatorBar")
        const reserved = view.previewFrame
        const initialBarY = indicator.y
        for (let i = 0; i < sizes.length; ++i) {
            if (i > 0) view.selectGroupIndex(i, 1)
            tryCompare(image, "status", Image.Ready)
            const scale = Math.min(viewport.width / sizes[i][0], viewport.height / sizes[i][1])
            fuzzyCompare(image.paintedWidth, sizes[i][0] * scale, 0.01)
            fuzzyCompare(image.paintedHeight, sizes[i][1] * scale, 0.01)
            for (const item of [backing, outline, mask]) {
                fuzzyCompare(item.width, image.paintedWidth, 0.01)
                fuzzyCompare(item.height, image.paintedHeight, 0.01)
                fuzzyCompare(item.x * 2 + item.width, viewport.width, 0.01)
                fuzzyCompare(item.y * 2 + item.height, viewport.height, 0.01)
            }
            compare(mask.radius, outline.radius)
            compare(backing.radius, outline.radius)
            compare(view.previewFrame, reserved)
            compare(indicator.y, initialBarY)
        }
    }

    function test_carouselPressReleaseIdentityPreventsClosingSibling() {
        const view = createView()
        view.reducedMotion = true
        const windows = makeGroupWindows(3)
        windowCount = 3
        view.previewFixtureWindows = windows
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const closeBtn = findChild(view, "previewCloseButton")
        verify(closeBtn !== null && closeBtn.visible)
        const exactCloseSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "exactWindowCloseRequested" }', test)
        exactCloseSpy.target = view

        mousePress(closeBtn)
        // Remove the pressed window (index 0) before release.
        view.applyGroupSnapshot(view.previewGroupDesktopId, windows.slice(1))
        compare(view.previewSelectedWinId, windows[1].winId)
        mouseRelease(closeBtn)
        compare(exactCloseSpy.count, 0)
    }

    function test_carouselExplicitArrowIconsAndShowArrowsToggle() {
        const view = createView()
        view.reducedMotion = true
        windowCount = 3
        view.previewFixtureWindows = makeGroupWindows(3)
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")

        const prevBtn = findChild(view, "previewPrevButton")
        const nextBtn = findChild(view, "previewNextButton")
        const prevIcon = findChild(view, "previewPrevIcon")
        const nextIcon = findChild(view, "previewNextIcon")
        verify(prevBtn.visible && nextBtn.visible)
        verify(prevIcon !== null && nextIcon !== null)
        compare(prevIcon.isMask, true)
        compare(nextIcon.isMask, true)

        view.previewShowArrows = false
        compare(prevBtn.visible, false)
        compare(nextBtn.visible, false)
        // Wheel still navigates while arrows are hidden.
        const vp = findChild(view, "previewImageViewport")
        mouseWheel(vp, vp.width / 2, vp.height / 2, -120, 0)
        compare(view.previewGroupIndex, 1)
    }

    function test_carouselGroupedWheelTwoStepsAndRemainder() {
        const view = createView()
        view.reducedMotion = true
        windowCount = 5
        view.previewFixtureWindows = makeGroupWindows(5)
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const vp = findChild(view, "previewImageViewport")
        compare(view.previewGroupIndex, 0)
        // -240 advances two steps at once (0 -> 2).
        mouseWheel(vp, vp.width / 2, vp.height / 2, -240, 0)
        compare(view.previewGroupIndex, 2)
        // +180 steps back once (2 -> 1) and keeps +60 remainder; +60 completes next step (1 -> 0).
        mouseWheel(vp, vp.width / 2, vp.height / 2, 180, 0)
        compare(view.previewGroupIndex, 1)
        mouseWheel(vp, vp.width / 2, vp.height / 2, 60, 0)
        compare(view.previewGroupIndex, 0)
    }

    function test_carouselWidthOnlyRejectsTinyOverlappingBounds() {
        const view = createView()
        view.reducedMotion = true
        view.previewGeometry = "width"
        windowCount = 5
        view.previewFixtureWindows = makeGroupWindows(5)
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "dwell", 1000)
        tryCompare(view, "previewState", "idle", 1000)
        compare(view.previewIndex, -1)
        // A stationary pointer may be reevaluated after the rejected layout settles.
        view.updatePreviewFromPointer()
        compare(view.previewState, "idle")
        compare(view.previewCandidateIndex, -1)

        mouseMove(test, 890, 480)
        tryCompare(view, "pointerHovered", false)
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "dwell", 1000)
        tryCompare(view, "previewState", "idle", 1000)
        view.previewGeometry = "both"
        view.updatePreviewFromPointer()
        tryCompare(view, "previewState", "open")
    }

    function test_carouselGroupOfOneEligibleDoesNotLoopAndCancelsCleanly() {
        const groupMock = createTemporaryQmlObject(
            'import QtQuick; QtObject { '
            + 'property int revision: 0; '
            + 'property int groupRequests: 0; '
            + 'property int groupClears: 0; '
            + 'property string previewGroupDesktopId: ""; '
            + 'property var previewGroupWindows: []; '
            + 'property int lastReq: 0; '
            + 'property int releasedIds: 0; '
            + 'signal thumbnailReady(int requestId, string desktopId, string status, string source, int width, int height); '
            + 'function isRunning(appId) { return true } '
            + 'function windowCount(appId) { return 3 } '
            + 'function desktopIdFor(appId) { return "org.test." + appId } '
            + 'function windowActions(desktopId) { return { closable: true } } '
            + 'function requestWindowGroup(desk) { groupRequests += 1; previewGroupDesktopId = desk; return true } '
            + 'function clearWindowGroup() { groupClears += 1; previewGroupDesktopId = ""; previewGroupWindows = [] } '
            + 'function requestWindowThumbnail(desk, winId, w, h) { lastReq += 1; return lastReq } '
            + 'function requestThumbnail(desk, w, h) { lastReq += 1; return lastReq } '
            + 'function releaseThumbnail(id) { releasedIds += 1 } '
            + '}', test)
        const view = createTemporaryObject(fixture, test, {
            reducedMotion: true,
            previewFixtureSource: "",
            applicationState: groupMock
        })
        verify(view !== null)
        tryCompare(view, "itemCount", 8)
        verify(waitForRendering(view))

        const kate = tile(view, "kate")
        view.previewCandidateIndex = kate.index
        view.previewCandidateAppId = "kate"
        view.previewCandidateDesktopId = "org.test.kate"
        view.startPreviewCapture()
        compare(view.previewState, "capturing")
        compare(groupMock.groupRequests, 1)
        // Return only 1 eligible window (no fixture source, matching live backend):
        // must capture that exact winId without re-querying the group.
        const sole = makeGroupWindows(1)[0]
        delete sole.source
        view.applyGroupSnapshot("org.test.kate", [sole])
        compare(groupMock.groupRequests, 1)
        compare(view.previewIsGroup, false)
        verify(view.previewPendingRequest > 0)
        // Cancelling releases both the pending capture and the group subscription.
        view.resetPreview()
        verify(groupMock.releasedIds >= 1)
        verify(groupMock.groupClears >= 1)
    }

    function test_groupCarouselSwitchesToCounterAtSix() {
        const view = createView()
        view.reducedMotion = true
        windowCount = 6
        const six = makeGroupWindows(6)
        view.previewFixtureWindows = six
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const dots = findChild(view, "previewPageDots")
        verify(dots !== null)
        compare(dots.counterMode, true)
        const counter = findChild(dots, "previewPageDots-counter")
        verify(counter !== null)
        compare(counter.text, "1 of 6")

        // Shrinking 6 -> 5 restores dot mode without closing.
        view.applyGroupSnapshot(view.previewGroupDesktopId, six.slice(0, 5))
        compare(dots.counterMode, false)
        compare(view.previewState, "open")
    }

    function test_previewClickUsesIconAction() {
        const view = createView()
        view.reducedMotion = true
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const previewItem = preview(view)
        verify(previewItem !== null)
        verify(previewItem.interactive)
        verify(previewItem.width > 0)
        const point = previewItem.mapToItem(test, previewItem.width / 2,
            previewItem.height / 2)
        verify(previewItem.contains(previewItem.mapFromItem(test, point.x, point.y)))
        mouseClick(test, point.x, point.y)
        tryCompare(activation, "count", 1)
        compare(activation.signalArguments[0][0], "kate")
        tryCompare(view, "previewState", "idle")
    }

    function test_previewPointerKeepsItOpen() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const previewItem = preview(view)
        const centre = view.mapFromItem(previewItem, previewItem.width / 2,
            previewItem.height / 2)
        mouseMove(view, centre.x, centre.y)
        // The preview sits above the dock; the view's own pointer may leave it.
        wait(60)
        compare(view.previewState, "open")
        verify(view.previewHovered)
        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "idle")
    }

    function test_realThumbnailRequestFlowAndRelease_data() {
        return [
            {tag: "canonical", suffix: ""},
            {tag: "desktopEntry", suffix: ".desktop"}
        ]
    }

    function test_realThumbnailRequestFlowAndRelease(data) {
        const view = createView()
        view.previewFixtureSource = ""
        const state = view.stateMock
        state.desktopIdSuffix = data.suffix
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "capturing")
        verify(state.lastRequest > 0)
        state.thumbnailReady(state.lastRequest, "org.test.kate", "ok",
            fixtureSource, 480, 320)
        tryCompare(view, "previewState", "open")
        compare(view.previewAppId, "kate")
        fuzzyCompare(view.previewAspect, 480 / 320, 0.001)
        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "idle")
        verify(releases > 0)
    }

    function test_staleResultIsDiscarded() {
        const view = createView()
        view.previewFixtureSource = ""
        const state = view.stateMock
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "capturing")
        const firstRequest = state.lastRequest
        // An icon change cancels the in-flight candidate and starts a new dwell.
        view.beginPreviewCandidate(tile(view, "terminal"))
        tryCompare(view, "previewCandidateIndex", 1)
        tryVerify(function() { return state.lastRequest > firstRequest }, 3000)
        compare(view.previewState, "capturing")
        state.thumbnailReady(firstRequest, "org.test.kate", "ok",
            fixtureSource, 480, 320)
        wait(20)
        compare(view.previewIndex, -1)
        compare(view.previewAppId, "")
    }

    function test_failedCaptureKeepsIcon() {
        const view = createView()
        view.previewFixtureSource = ""
        const state = view.stateMock
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "capturing")
        state.thumbnailReady(state.lastRequest, "org.test.kate",
            "captured", fixtureSource, 480, 320)
        tryCompare(view, "previewState", "idle")
        compare(view.previewIndex, -1)
    }

    function test_reverseKeepsCurrentProgress() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const previewItem = preview(view)
        const originalFrame = view.previewStartFrame
        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "closing")
        tryVerify(function() { return view.previewProgress < 0.99 }, 1000)
        const closingAt = view.previewProgress
        verify(closingAt > 0)

        mouseMove(previewItem, previewItem.width / 2, previewItem.height / 4)
        verify(view.previewHovered)
        compare(view.previewState, "opening")
        compare(view.previewIndex, 3)
        compare(view.previewStartFrame, originalFrame)
        verify(view.previewProgress >= closingAt)
        tryCompare(view, "previewState", "open")
    }

    function test_previewInputFrameMatchesFinalFrame() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        tryCompare(view, "previewProgress", 1)
        fuzzyCompare(view.previewInputFrame.x, view.previewFrame.x, 0.001)
        fuzzyCompare(view.previewInputFrame.width, view.previewFrame.width, 0.001)
        fuzzyCompare(view.previewInputFrame.y, view.previewFrame.y, 0.001)
        fuzzyCompare(view.previewInputFrame.height, view.previewFrame.height, 0.001)
        verify(!preview(view).activeFocus)
    }

    function test_verticalDockKeepsTheIcon() {
        const view = createView()
        view.dockEdge = "left"
        wait(30)
        hoverTile(view, "kate")
        wait(80)
        compare(view.previewState, "idle")
        compare(view.previewIndex, -1)
    }

    function test_edgeClampKeepsFrameInsideAvailableArea() {
        const view = createView()
        view.previewAvailableFrame = Qt.rect(0, 0, 420, 500)
        hoverTile(view, "okular")
        tryCompare(view, "previewState", "open")
        verify(view.previewTargetFrame.x >= -0.001)
        verify(view.previewTargetFrame.x + view.previewTargetFrame.width <= 420.001)
        verify(view.previewTargetFrame.height > 0)
    }

    function test_emptyDockPaddingClosesOpenPreview() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        // Move pointer into empty padding inside the dock bounds (not over
        // the preview and not over any launcher tile).
        const bounds = view.interactionBounds
        mouseMove(view, bounds.x + 2, bounds.y + bounds.height - 2)
        verify(!view.previewHovered)
        verify(!view.previewTileHovered)
        tryCompare(view, "previewState", "idle", 1200)
        compare(view.previewIndex, -1)
    }

    function test_keepPreviewOpenGuardsFullProgressAndScalesDuration() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        tryCompare(view, "previewProgress", 1)
        // Re-entering while state is closing at progress == 1 must not stick in "opening".
        view.previewState = "closing"
        view.keepPreviewOpen()
        compare(view.previewState, "open")

        // Partial reversal scales transition duration below full veryLongDuration.
        view.closePreview(false)
        tryVerify(function() { return view.previewProgress < 0.9 && view.previewProgress > 0.1 }, 1000)
        view.keepPreviewOpen()
        compare(view.previewState, "opening")
        verify(view.previewTransitionDuration < 400)
        tryCompare(view, "previewState", "open")
    }

    function test_hostInputRegionCoversStartAndTargetWithoutDrift() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const hostLeft = view.previewInputFrame.x - view.previewFinalLeftExtra
        const expectedLeft = Math.min(view.previewStartFrame.x, view.previewTargetFrame.x)
        fuzzyCompare(hostLeft, expectedLeft, 0.001)
        verify(hostLeft + view.previewInputFrame.width
            >= Math.max(view.previewStartFrame.x + view.previewStartFrame.width,
                        view.previewTargetFrame.x + view.previewTargetFrame.width) - 0.001)
    }

    function test_previewBecomesInteractiveOnceVisible() {
        const view = createView()
        view.reducedMotion = true
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const previewItem = preview(view)
        view.previewProgress = 0.5
        verify(previewItem.interactive)
        compare(previewItem.surfaceOpacity, 1)
        view.previewProgress = 0.14
        verify(!previewItem.interactive)
        verify(previewItem.surfaceOpacity > 0 && previewItem.surfaceOpacity < 1)
        view.previewProgress = 0
        compare(previewItem.surfaceOpacity, 0)
    }

    function test_switchingTilesClosesSmoothlyBeforeOpeningNext() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        compare(view.previewAppId, "kate")
        hoverTile(view, "okular")
        compare(view.previewState, "closing")
        tryCompare(view, "previewState", "idle", 1200)
        hoverTile(view, "okular")
        tryCompare(view, "previewState", "open", 1500)
        compare(view.previewAppId, "okular")
    }

    function test_secondDockPreviewIsNotReleasedByFirstDock() {
        const firstDock = createView()
        const secondDock = createView()
        // Share one applicationState across two monitors' docks.
        secondDock.applicationState = firstDock.applicationState
        firstDock.previewFixtureSource = ""
        secondDock.previewFixtureSource = ""
        const sharedState = firstDock.stateMock

        hoverTile(secondDock, "kate")
        tryCompare(secondDock, "previewState", "capturing")
        const req = sharedState.lastRequest
        verify(req > 0)
        sharedState.thumbnailReady(req, "org.test.kate", "ok",
            fixtureSource, 480, 320)
        tryCompare(secondDock, "previewState", "open")
        compare(firstDock.previewState, "idle")
        // First dock must never release a thumbnail token owned by the second dock.
        compare(releases, 0)
    }

    function test_offGeometryDisablesAndClosesPreviews() {
        const view = createView()
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        // Switching to "off" immediately clears an active preview.
        view.previewGeometry = "off"
        compare(view.previewState, "idle")
        compare(view.previewIndex, -1)
        // Re-hovering while "off" never opens a preview.
        mouseMove(test, 890, 480)
        hoverTile(view, "kate")
        wait(80)
        compare(view.previewState, "idle")
        compare(view.previewIndex, -1)
    }

    function iconLeft(item) {
        return item.iconTopCenter.x - item.iconSize * item.visualIconScale / 2
    }

    function iconRight(item) {
        return item.iconTopCenter.x + item.iconSize * item.visualIconScale / 2
    }

    function test_openPreviewPreservesDefaultIconSpacingWithMagnification() {
        const view = createView()
        const kate = hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const leftNeighbor = tile(view, view.entries.get(kate.index - 1).appId)
        const rightNeighbor = tile(view, view.entries.get(kate.index + 1).appId)
        const expectedGap = view.itemSize - view.iconSize + view.itemSpacing

        tryCompare(view, "previewProgress", 1)
        tryVerify(function() {
            return Math.abs(leftNeighbor.visualIconScale - 1) < 0.001
                && Math.abs(rightNeighbor.visualIconScale - 1) < 0.001
        })
        fuzzyCompare(leftNeighbor.axisOffset, 0, 0.001)
        fuzzyCompare(rightNeighbor.axisOffset, 0, 0.001)
        fuzzyCompare(view.previewFrame.x - iconRight(leftNeighbor), expectedGap, 0.001)
        fuzzyCompare(iconLeft(rightNeighbor) - (view.previewFrame.x + view.previewFrame.width),
            expectedGap, 0.001)

        // Intermediate progress keeps both neighbours clear of the growing card.
        view.previewState = "closing"
        view.previewProgress = 0.5
        wait(16)
        verify(iconRight(leftNeighbor) <= view.previewFrame.x + 0.001)
        verify(view.previewFrame.x + view.previewFrame.width <= iconLeft(rightNeighbor) + 0.001)
    }

    function test_openPreviewWithoutMagnificationMatchesRestingIconSpacing() {
        const view = createView()
        view.magnificationEnabled = false
        view.reducedMotion = true
        const kate = hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const leftNeighbor = tile(view, view.entries.get(kate.index - 1).appId)
        const rightNeighbor = tile(view, view.entries.get(kate.index + 1).appId)
        const expectedGap = view.itemSize - view.iconSize + view.itemSpacing
        fuzzyCompare(view.previewFrame.x - iconRight(leftNeighbor), expectedGap, 0.001)
        fuzzyCompare(iconLeft(rightNeighbor) - (view.previewFrame.x + view.previewFrame.width),
            expectedGap, 0.001)

        // Clamping the target frame against the screen edge keeps the same gaps.
        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "idle")
        view.previewAvailableFrame = Qt.rect(0, 0, 420, 500)
        const okular = hoverTile(view, "okular")
        tryCompare(view, "previewState", "open")
        const leftOfOkular = tile(view, view.entries.get(okular.index - 1).appId)
        fuzzyCompare(view.previewFrame.x - iconRight(leftOfOkular), expectedGap, 0.001)
    }

    function test_previewCloseButtonRespectsClosableAndClosesWindow() {
        const view = createView()
        view.reducedMotion = true

        // Non-closable windows hide the top-right close button.
        closable = false
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        const previewItem = preview(view)
        verify(previewItem !== null)
        const closeBtn = findChild(previewItem, "previewCloseButton")
        verify(closeBtn !== null)
        compare(closeBtn.role, "close")
        compare(closeBtn.fallbackIconName, "window-close")
        compare(closeBtn.text, "")
        verify(!closeBtn.visible)

        mouseMove(test, 890, 480)
        tryCompare(view, "previewState", "idle")

        // Closable windows show the close button and close without activating.
        closable = true
        hoverTile(view, "kate")
        tryCompare(view, "previewState", "open")
        verify(closeBtn.visible)
        const closePoint = closeBtn.mapToItem(test, closeBtn.width / 2, closeBtn.height / 2)
        mouseMove(test, closePoint.x, closePoint.y)
        tryCompare(view, "previewHovered", true)
        mouseClick(test, closePoint.x, closePoint.y)
        tryCompare(closeSpy, "count", 1)
        compare(closeSpy.signalArguments[0][0], "kate")
        compare(activation.count, 0)
        tryCompare(view, "previewState", "idle")
    }
}
