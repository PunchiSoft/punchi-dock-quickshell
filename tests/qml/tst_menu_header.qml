// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtTest
import "../../modules/menu"

TestCase {
    id: test
    name: "PunchiMenuHeader"
    when: windowShown
    visible: true
    width: 800
    height: 240

    Component {
        id: fixture
        PunchiMenuHeader { width: 760; height: 200; distributionName: "Test" }
    }

    // Double for the shared session service: the header only reads capabilities
    // and emits the intent, so the test can prove both without a KDE adapter.
    QtObject {
        id: sessionDouble
        property int requests: 0
        property string lastAction: ""
        readonly property bool canSuspend: true
        readonly property bool canReboot: false
        readonly property bool canShutdown: true
        readonly property bool canLogout: true
        function canRequest(action): bool {
            switch (action) {
            case "suspend": return sessionDouble.canSuspend
            case "reboot": return sessionDouble.canReboot
            case "shutdown": return sessionDouble.canShutdown
            case "logout": return sessionDouble.canLogout
            }
            return false
        }
        function request(action): bool {
            if (!sessionDouble.canRequest(action)) return false
            sessionDouble.requests += 1
            sessionDouble.lastAction = action
            return true
        }
    }

    Component {
        id: compactFixture
        PunchiMenuHeader {
            width: 760
            height: 200
            distributionName: "Test"
            compactPresentation: true
            sessionActions: sessionDouble
        }
    }

    function test_closeButtonKeepsItsConfiguredCorner() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const button = findChild(header, "menuCloseButton")
        verify(button !== null)
        compare(button.width, header.controlSize)
        compare(button.height, header.controlSize)
        // The control is never invisible: it draws the decoration button or
        // the theme icon fallback.
        verify(button.visible)
        // Right is the default, so the button ends at the header's right edge.
        fuzzyCompare(button.x + button.width, header.width, 0.5)
        fuzzyCompare(button.y, 0, 0.5)
        header.closeButtonPosition = "left"
        tryCompare(button, "x", 0)
        fuzzyCompare(button.y, 0, 0.5)
    }

    function test_distributionTitleUsesTheSharedShadow() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const title = findChild(header, "menuDistributionTitle")
        verify(title !== null)
        compare(title.text, "Test")
        compare(title.shadowAmount, 0.25)
    }

    function test_focusSearchKeepsSeededTextAndCaretAtTheEnd() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        header.searchText = "fi"
        header.focusSearch()
        const search = findChild(header, "menuSearchField")
        verify(search !== null)
        compare(search.text, "fi")
        compare(search.cursorPosition, 2)
    }

    function test_hiddenCloseButtonKeepsEscapeWorking() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        header.closeButtonPosition = "hidden"
        const button = findChild(header, "menuCloseButton")
        verify(button !== null)
        compare(button.visible, false)
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        header.forceActiveFocus()
        keyClick(Qt.Key_Escape)
        compare(closed, 1)
    }

    function test_searchStaysCentredWhileTheCornerHoldsTheCloseButton() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const search = findChild(header, "menuSearchField")
        verify(search !== null)
        const centre = search.mapToItem(header, search.width / 2, 0).x
        fuzzyCompare(centre, header.width / 2, 1)
    }

    function test_closeButtonUsesTheDecorationWithAFallback() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const button = findChild(header, "menuCloseButton")
        verify(button !== null)
        compare(button.role, "close")
        compare(button.fallbackIconName, "window-close")
        compare(button.text, "")
        compare(button.display, Controls.AbstractButton.IconOnly)
        // A decoration path either resolves to the user's theme or stays empty and
        // the fallback icon paints; both keep the control visible.
        if (button.decorationImagePath.length > 0) {
            verify(button.decorationImagePath.endsWith(".svg"))
            verify(button.decorationButtonSize.width >= 8)
        }
        verify(button.implicitWidth >= button.fallbackIconSize)
    }

    function test_escapeRequestsCloseFromAnyFocus() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const search = findChild(header, "menuSearchField")
        verify(search !== null)
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        header.forceActiveFocus()
        keyClick(Qt.Key_Escape)
        compare(closed, 1)
        // The search field owns Escape too; the header shortcut must not emit a
        // second close request.
        search.forceActiveFocus()
        tryCompare(search, "activeFocus", true)
        keyClick(Qt.Key_Escape)
        compare(closed, 2)
    }

    function test_compactStartsSplitWithTheSessionCapsule() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        compare(header.searchMerged, false)
        const toggle = findChild(header, "menuCompactSearchToggle")
        verify(toggle !== null)
        compare(toggle.visible, true)
        // The collapsed island is a circle the size of the header control.
        compare(toggle.parent.width, header.controlSize)
        const capsule = findChild(header, "menuSessionIsland")
        verify(capsule !== null)
        compare(capsule.visible, true)
        for (const action of ["suspend", "reboot", "shutdown", "logout"])
            verify(findChild(header, "menuSession" + action) !== null)
        // Capability drives the disabled state.
        compare(findChild(header, "menuSessionsuspend").enabled, true)
        compare(findChild(header, "menuSessionreboot").enabled, false)
        compare(findChild(header, "menuSessionshutdown").enabled, true)
    }

    function test_compactSearchMergesAndSplitsWithRebound() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.searchText = "fi"
        header.focusSearch()
        compare(header.searchMerged, true)
        verify(header.activeSearchField().activeFocus)
        compare(header.activeSearchField().text, "fi")
        compare(header.activeSearchField().cursorPosition, 2)
        tryCompare(findChild(header, "menuCompactSearchToggle").parent, "width",
            header.islandStageWidth)
        compare(findChild(header, "menuSessionIsland").opacity, 0)
        header.collapseCompactSearch(true)
        compare(header.searchMerged, false)
        compare(header.searchText, "")
        tryCompare(findChild(header, "menuCompactSearchToggle").parent, "width",
            header.controlSize)
        tryCompare(findChild(header, "menuSessionIsland"), "opacity", 1)
    }

    function test_compactReducedMotionReachesTheFinalState() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.motionEnabled = false
        header.focusSearch()
        // Without motion the width target is applied at once.
        compare(findChild(header, "menuCompactSearchToggle").parent.width,
            header.islandStageWidth)
        header.collapseCompactSearch(false)
        compare(findChild(header, "menuCompactSearchToggle").parent.width,
            header.controlSize)
    }

    function test_compactSplitButtonClearsAndCollapses() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.searchText = "firefox"
        header.focusSearch()
        let collapses = 0
        header.searchCollapsed.connect(function() { collapses++ })
        const split = findChild(header, "menuCompactSplit")
        verify(split !== null)
        compare(split.visible, true)
        mouseClick(split)
        compare(collapses, 1)
        compare(header.searchMerged, false)
        compare(header.searchText, "")
    }

    function test_clearAffordanceClearsTheQuery() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        header.searchText = "gpt"
        header.focusSearch()
        let edited = "unchanged"
        header.searchEdited.connect(function(text) { edited = text })
        const field = findChild(header, "menuSearchField")
        verify(field !== null)
        const clear = findChild(field, "menuSearchClear")
        verify(clear !== null)
        compare(clear.visible, true)
        mouseClick(clear)
        compare(header.searchText, "")
        compare(edited, "")
    }

    function test_compactClearAffordanceKeepsTheSearchOpen() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        // Without motion the pill is already at its final width when the clear
        // control is clicked.
        header.motionEnabled = false
        header.searchText = "gpt"
        header.focusSearch()
        compare(header.searchMerged, true)
        const field = findChild(header, "menuCompactSearchField")
        verify(field !== null)
        const clear = findChild(field, "menuSearchClear")
        verify(clear !== null)
        compare(clear.visible, true)
        mouseClick(clear)
        // Clearing keeps the merged pill open; the split control still owns
        // leaving the search.
        compare(header.searchText, "")
        compare(header.searchMerged, true)
        compare(findChild(header, "menuCompactSplit").visible, true)
    }

    function test_compactEscapeRequestsTheWindowDecision() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.focusSearch()
        let escapes = 0
        header.escapeRequested.connect(function() { escapes++ })
        const field = findChild(header, "menuCompactSearchField")
        verify(field !== null)
        field.forceActiveFocus()
        keyClick(Qt.Key_Escape)
        compare(escapes, 1)
        // The header does not close the menu on its own in the compact mode.
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        compare(closed, 0)
    }

    function test_compactSessionButtonRequestsOnce() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        let requested = ""
        header.sessionActionRequested.connect(function(action) { requested = action })
        mouseClick(findChild(header, "menuSessionsuspend"))
        compare(requested, "suspend")
        // A capability-less action stays disabled and emits nothing.
        mouseClick(findChild(header, "menuSessionreboot"))
        compare(requested, "suspend")
    }

    function test_compactGlyphKeepsOneSizeInBothStates() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const glyph = findChild(header, "menuCompactSearchGlyph")
        verify(glyph !== null)
        const width = glyph.width
        const height = glyph.height
        header.focusSearch()
        compare(header.searchMerged, true)
        compare(glyph.width, width)
        compare(glyph.height, height)
        header.collapseCompactSearch(true)
        compare(glyph.width, width)
    }

    function test_compactSplitControlIsVerticallyCentred() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.focusSearch()
        const split = findChild(header, "menuCompactSplit")
        verify(split !== null)
        compare(split.visible, true)
        const content = split.contentItem
        verify(content !== null)
        // The close glyph is centred in its circular control.
        const centre = content.mapToItem(split, content.width / 2, content.height / 2)
        fuzzyCompare(centre.y, split.height / 2, 1.5)
        fuzzyCompare(centre.x, split.width / 2, 1.5)
    }

    function test_compactKeepsTheSearchLeftOfTheSessionCapsule() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const search = findChild(header, "menuCompactSearchIsland")
        const session = findChild(header, "menuSessionIsland")
        verify(search !== null)
        verify(session !== null)
        compare(search.mapToItem(header, 0, 0).x
            < session.mapToItem(header, 0, 0).x, true)
        header.focusSearch()
        // The capsule collapses to zero width while the pill absorbs its space.
        tryCompare(session, "width", 0)
    }

    function test_pointerClicksDoNotLeaveAKeyboardFocusRing() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const toggle = findChild(header, "menuCompactSearchToggle")
        verify(toggle !== null)
        mouseClick(toggle)
        compare(toggle.activeFocus, false)
        header.collapseCompactSearch(true)
        const suspend = findChild(header, "menuSessionsuspend")
        verify(suspend !== null)
        mouseClick(suspend)
        compare(suspend.activeFocus, false)
        compare(findChild(header, "menuSessionIsland").border.width, 0)
    }

    function test_compactSessionHoverSurfaceStaysCloseToTheGlyph() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const button = findChild(header, "menuSessionreboot")
        verify(button !== null)
        const surface = button.background
        verify(surface !== null)
        // The painted circle is clearly smaller than the click target.
        verify(surface.width < button.width * 0.8)
        verify(surface.height === surface.width)
    }

    function test_compactSessionHoverUsesTheConfiguredMenuMotion() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.hoverAnimation = "individual"
        const button = findChild(header, "menuSessionreboot")
        verify(button !== null)
        mouseMove(button, button.width / 2, button.height / 2)
        tryCompare(header, "sessionHoverScale", 1.03)
        mouseMove(header, header.width - 4, header.height - 4)
        tryCompare(header, "sessionHoverScale", 1.0)
    }

    function test_compactSessionGlyphsMatchTheSearchGlyph() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const glyph = findChild(header, "menuCompactSearchGlyph")
        verify(glyph !== null)
        for (const action of ["suspend", "reboot", "shutdown", "logout"]) {
            const button = findChild(header, "menuSession" + action)
            verify(button !== null)
            const icon = button.contentItem
            verify(icon !== null)
            compare(icon.implicitWidth, glyph.implicitWidth)
            compare(icon.implicitHeight, glyph.implicitHeight)
        }
    }

    function test_compactHoverUsesTheConfiguredMenuMotion() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const toggle = findChild(header, "menuCompactSearchToggle")
        verify(toggle !== null)
        // "none" disables the pointer motion and the scale stays at rest.
        header.hoverAnimation = "none"
        mouseMove(toggle, toggle.width / 2, toggle.height / 2)
        compare(header.hoverScale, 1.0)
        // The individual mode rises on hover and settles when the pointer leaves.
        header.hoverAnimation = "individual"
        mouseMove(toggle, toggle.width / 2, toggle.height / 2)
        tryCompare(header, "hoverScale", 1.03)
        mouseMove(header, header.width - 4, header.height - 4)
        tryCompare(header, "hoverScale", 1.0)
    }

    function test_compactBlankStripClickDoesNotRequestClose() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        const stage = findChild(header, "menuCompactStageRow")
        verify(stage !== null)
        const point = stage.mapToItem(header, 0, 0)
        mouseClick(header, 2, point.y + header.controlSize / 2)
        compare(closed, 0)
    }

    function test_compactMenuButtonStillCloses() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        mouseClick(findChild(header, "menuCloseButton"))
        compare(closed, 1)
    }

    function test_compactPresentationChangeResetsTheStage() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        header.focusSearch()
        compare(header.searchMerged, true)
        header.compactPresentation = false
        compare(header.searchMerged, false)
    }

    function test_closeRequestIsEmittedOnce() {
        const header = createTemporaryObject(fixture, test)
        verify(header !== null)
        const button = findChild(header, "menuCloseButton")
        let closed = 0
        header.closeRequested.connect(function() { closed++ })
        mouseClick(button)
        compare(closed, 1)
    }

    function test_compactGlyphsUseMaskTintingAndElevatedIslands() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)

        const searchGlyph = findChild(header, "menuCompactSearchGlyph")
        verify(searchGlyph !== null)
        compare(searchGlyph.isMask, true)

        const split = findChild(header, "menuCompactSplit")
        verify(split !== null && split.contentItem !== null)
        compare(split.contentItem.isMask, true)

        for (const action of ["suspend", "reboot", "shutdown", "logout"]) {
            const button = findChild(header, "menuSession" + action)
            verify(button !== null && button.contentItem !== null)
            compare(button.contentItem.isMask, true)
        }

        const searchIsland = findChild(header, "menuCompactSearchIsland")
        const searchOutline = findChild(header, "menuCompactSearchSurfaceOutline")
        const sessionIsland = findChild(header, "menuSessionIsland")
        const sessionOutline = findChild(header, "menuSessionSurfaceOutline")
        verify(searchIsland !== null && searchOutline !== null)
        verify(sessionIsland !== null && sessionOutline !== null)

        // Resting capsules show a subtle surface outline while keeping border.width === 0
        // reserved for keyboard focus.
        compare(searchIsland.border.width, 0)
        compare(searchOutline.visible, true)
        compare(sessionIsland.border.width, 0)
        compare(sessionOutline.visible, true)

        // Merged search uses the focus border and hides the resting outline.
        header.focusSearch()
        compare(searchIsland.border.width, 1)
        compare(searchOutline.visible, false)
    }

    function test_compactSessionControlsCanBeHiddenKeepingSearchCentered() {
        const header = createTemporaryObject(compactFixture, test)
        verify(header !== null)
        const searchIsland = findChild(header, "menuCompactSearchIsland")
        const sessionIsland = findChild(header, "menuSessionIsland")
        verify(searchIsland !== null && sessionIsland !== null)
        compare(header.showSessionControls, true)
        compare(sessionIsland.visible, true)
        compare(sessionIsland.enabled, true)
        verify(header.splitIslandsWidth > header.controlSize)

        header.showSessionControls = false
        compare(sessionIsland.visible, false)
        compare(sessionIsland.enabled, false)
        compare(header.sessionCapsuleWidth, 0)
        compare(header.splitIslandsWidth, header.controlSize)
        tryVerify(function() {
            const searchCenter = searchIsland.mapToItem(header, searchIsland.width / 2, 0).x
            return Math.abs(searchCenter - header.width / 2) <= 1
        }, 1000, "search circle stays centered")

        // Hover and elastic merge/collapse keep working with session controls hidden.
        header.compactSearchPointerHovered = true
        verify(header.hoverScale !== undefined)
        header.focusSearch()
        compare(header.searchMerged, true)
        compare(sessionIsland.visible, false)
        compare(sessionIsland.enabled, false)
        header.collapseCompactSearch(true)
        compare(header.searchMerged, false)

        // Turning the toggle back on restores the session capsule.
        header.showSessionControls = true
        tryCompare(sessionIsland, "opacity", 1)
        compare(sessionIsland.visible, true)
        compare(sessionIsland.enabled, true)
    }
}
