// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtTest
import org.kde.kirigami as Kirigami
import "../../config"
import "../../modules/topbar"

TestCase {
    id: test
    name: "TopBarView"
    when: windowShown
    width: 1280
    height: 800
    Component {
        id: fixture
        PunchiTopBarView {
            width: 1280
            height: 800
            now: new Date(2026, 10, 27, 18, 7)
        }
    }
    Component {
        id: narrowFixture
        PunchiTopBarView {
            width: 380
            height: 800
            now: new Date(2026, 10, 27, 18, 7)
        }
    }
    Component { id: calendarFixture; PunchiTopBarCalendar { now: new Date(2026, 10, 27, 18, 7) } }
    Component {
        id: reducedMotionFixture
        PunchiTopBarView {
            width: 1280
            height: 800
            reducedMotion: true
            now: new Date(2026, 10, 27, 18, 7)
        }
    }
    Component { id: spyComponent; SignalSpy {} }

    function test_barExposesEveryTriggerWithAnAccessibleName(): void {
        const view = createTemporaryObject(fixture, test)
        const menu = findChild(view, "punchiMenuButton")
        const search = findChild(view, "topBarSearch")
        const controls = findChild(view, "topBarQuickControls")
        const clock = findChild(view, "topBarClock")
        verify(menu !== null && search !== null && controls !== null && clock !== null)
        compare(menu.Accessible.name, "Punchi menu")
        compare(search.Accessible.name, "Search with KRunner")
        compare(controls.Accessible.name, "Quick controls")
        compare(clock.Accessible.name, view.now.toLocaleString(Qt.locale(), Locale.LongFormat))
        const clockTip = findChild(clock, "topBarClockTooltip")
        verify(clockTip !== null)
        compare(clockTip.text, view.clockFullText)
        compare(clockTip.preferredEdge, "bottom")
        verify(clockTip.background && clockTip.background.tailHeight > 0)
        verify(view.barHeight > 0)
        compare(view.implicitHeight, view.barHeight)
    }
    function test_panelDimensionsDriveSurfaceAndIconClamp(): void {
        const view = createTemporaryObject(fixture, test)
        const surface = findChild(view, "topBarSurface")
        view.floatingMode = "none"
        view.configuredBarHeight = 64
        view.configuredIconSize = 40
        compare(view.barHeight, 64)
        tryCompare(surface, "height", 64)
        verify(view.effectiveIconSize <= view.barHeight - view.edgeMargin * 2 - 4)
        view.configuredBarHeight = 36
        wait(0)
        compare(view.barHeight, 36)
        verify(view.effectiveIconSize < view.configuredIconSize)
        // The numeric percentage only applies to the Custom profile; the
        // default Auto profile must ignore it.
        wait(0)
        compare(view.controlCenterMode, "auto")
        compare(view.controlCenterCustom, false)
        view.controlCenterCustom = true
        view.controlCenterScale = 125
        wait(0)
        fuzzyCompare(view.controlCenterWidth, Kirigami.Units.gridUnit * 21 * 1.25, 0.01)
    }
    function test_controlCenterSizeModesResolveTheirWidths(): void {
        const view = createTemporaryObject(fixture, test)
        const gu = Kirigami.Units.gridUnit
        view.controlCenterCustom = false
        view.controlCenterMode = "small"
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 17, 0.01)
        compare(view.controlCenterSize.singleColumn, true)
        view.controlCenterMode = "medium"
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 21, 0.01)
        compare(view.controlCenterSize.singleColumn, false)
        view.controlCenterMode = "large"
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 26, 0.01)
        view.controlCenterMode = "full"
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 21, 0.01)
        compare(view.controlCenterSize.fillHeight, true)
        view.controlCenterCustom = true
        view.controlCenterScale = 75
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 21 * 0.75, 0.01)
        view.controlCenterScale = 150
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 21 * 1.5, 0.01)
        view.controlCenterCustom = false
        wait(0)
        fuzzyCompare(view.controlCenterWidth, gu * 21, 0.01)
    }
    function test_fullHeightFillsTheUsableAreaBelowTheBar(): void {
        const view = createTemporaryObject(fixture, test)
        view.controlCenterMode = "full"
        view.openQuickControls()
        let popup = null
        tryVerify(function() {
            popup = findChild(view, "topBarQuickControlsPopup")
            return popup !== null && popup.visible
        }, 5000, "the quick-controls popup opens")
        verify(waitForRendering(view))
        wait(0)
        const card = findChild(view, "topBarControlsCard")
        verify(popup !== null && card !== null)
        compare(card.fillHeight, true)
        fuzzyCompare(card.implicitHeight, card.maximumHeight, 0.01)
        verify(popup.y >= popup.screenMargin)
        verify(popup.y + popup.height <= view.height - popup.screenMargin + 1)
        verify(popup.y + popup.height <= view.workArea.y + view.workArea.height - popup.screenMargin + 1)
    }
    function test_controlCenterHonorsTheInjectedWorkArea(): void {
        const view = createTemporaryObject(fixture, test)
        view.workArea = Qt.rect(0, 0, 1280, 640)
        view.controlCenterMode = "full"
        view.openQuickControls()
        let popup = null
        tryVerify(function() {
            popup = findChild(view, "topBarQuickControlsPopup")
            return popup !== null && popup.visible
        }, 5000, "the quick-controls popup opens")
        wait(0)
        verify(popup.y + popup.height <= popup.availableBottom + 1)
        verify(popup.availableBottom <= view.workArea.height)
        // A short control-centre popup still starts right below its anchor
        // instead of being pushed to the usable bottom.
        view.controlCenterMode = "small"
        wait(0)
        verify(Math.abs(popup.y
            - (popup.anchorBottomY + popup.anchorGap)) <= 1)
        // A narrower usable width clamps the preferred profile.
        view.workArea = Qt.rect(0, 0, 300, 640)
        view.controlCenterMode = "large"
        wait(0)
        verify(view.controlCenterWidth <= 300)
        verify(popup.availableRight - popup.availableLeft <= 300)
        // Very little height: the chrome cannot push the popup above the
        // trigger; the surface is clipped below the usable bottom instead.
        view.workArea = Qt.rect(0, 0, 1280, 60)
        wait(0)
        verify(popup.y >= popup.anchorBottomY, "popup stays below its anchor")
        verify(popup.y + popup.height <= popup.availableBottom + 1)
    }
    function test_allTopBarPopupsKeepUniformClearanceBelowBar(): void {
        for (const mode of ["none", "panel"]) {
            const view = createTemporaryObject(fixture, test, {
                floatingMode: mode,
                configuredBarHeight: 56,
                panelShowAll: true,
                clockPopupMode: "balloon"
            })
            wait(0)
            const surface = findChild(view, "topBarSurface")
            verify(surface !== null)
            const barBottom = surface.y + surface.height

            view.openCalendar()
            const clockPopup = findChild(view, "topBarCalendarPopup")
            tryVerify(() => clockPopup !== null && clockPopup.visible)
            compare(clockPopup.anchorGap, Kirigami.Units.largeSpacing)
            verify(clockPopup.rawAnchorBottomY < barBottom,
                "inset Clock Well anchor sits inside the panel bar")
            fuzzyCompare(clockPopup.y, barBottom + clockPopup.anchorGap, 1)

            view.openMenu()
            const menuPopup = findChild(view, "topBarMenuPopup")
            tryVerify(() => menuPopup !== null && menuPopup.visible)
            compare(menuPopup.anchorGap, clockPopup.anchorGap)
            fuzzyCompare(menuPopup.y, barBottom + menuPopup.anchorGap, 1)

            view.openQuickControls()
            const controlsPopup = findChild(view, "topBarQuickControlsPopup")
            tryVerify(() => controlsPopup !== null && controlsPopup.visible)
            compare(controlsPopup.anchorGap, clockPopup.anchorGap)
            fuzzyCompare(controlsPopup.y, barBottom + controlsPopup.anchorGap, 1)

            view.openEntry("volume", findChild(view, "panelIndicator-volume"))
            const entryPopup = findChild(view, "topBarEntryPopup")
            tryVerify(() => entryPopup !== null && entryPopup.visible)
            compare(entryPopup.anchorGap, clockPopup.anchorGap)
            fuzzyCompare(entryPopup.y, barBottom + entryPopup.anchorGap, 1)

            view.destroy()
        }
    }
    function test_menuButtonLabelIconAndNarrowPanel(): void {
        const view = createTemporaryObject(fixture, test)
        const button = view.menuButton
        const label = findChild(button, "topBarButtonLabel")
        const icon = findChild(button, "topBarButtonIcon")
        verify(button !== null && label !== null && icon !== null)
        compare(view.menuButtonIcon, "start-here-kde")
        compare(view.menuButtonShowText, true)
        compare(view.menuButtonText, "")
        compare(view.menuButtonLabel, "Punchi")
        compare(button.text, "Punchi")
        compare(button.showLabel, true)
        compare(button.Accessible.name, "Punchi menu")
        view.menuButtonText = "Mi menú"
        compare(view.menuButtonLabel, "Mi menú")
        compare(button.text, "Mi menú")
        // Empty or whitespace-only labels fall back to Punchi.
        view.menuButtonText = "   "
        compare(view.menuButtonLabel, "Punchi")
        view.menuButtonText = "Un texto de menú mucho más largo que el ancho disponible"
        wait(0)
        compare(label.elide, Text.ElideRight)
        compare(label.textFormat, Text.PlainText)
        const tooltip = findChild(button, "topBarButtonTooltip")
        verify(tooltip !== null)
        compare(tooltip.textFormat, Text.PlainText)
        compare(button.font, Kirigami.Theme.defaultFont)
        verify(label.width <= view.menuButtonMaximumLabelWidth + 1, "the label is truncated")
        verify(button.width <= button.iconSize + view.menuButtonMaximumLabelWidth
            + button.leftPadding + button.rightPadding + Kirigami.Units.smallSpacing + 2,
            "the button width is bounded")
        view.menuButtonShowText = false
        wait(0)
        compare(button.showLabel, false)
        compare(button.Accessible.name, "Punchi menu")
        verify(button.enabled)
        verify(button.iconName.length > 0, "the icon source remains")
        verify(button.implicitWidth <= button.iconSize + button.leftPadding
            + button.rightPadding + 2, "icon-only does not reserve the label")
        // Icon-only keeps the action.
        const menuPopup = findChild(view, "topBarMenuPopup")
        button.clicked()
        tryCompare(menuPopup, "visible", true)
        view.closePopups()
        tryCompare(menuPopup, "visible", false)
        // A narrow panel keeps the icon and drops the label; the text stays
        // stored for a later wider layout.
        view.menuButtonShowText = true
        view.menuButtonText = "Texto guardado"
        view.width = 380
        wait(0)
        compare(view.showLabels, false)
        compare(button.showLabel, false)
        verify(button.iconName.length > 0, "the icon source remains on a narrow panel")
        view.width = 1280
        wait(0)
        compare(button.showLabel, true)
        compare(button.text, "Texto guardado")
        // The saved preference is kept even when the theme no longer has it;
        // the icon falls back to the default.
        view.menuButtonIcon = "folder"
        compare(button.iconName, "folder")
        view.menuButtonIcon = "punchi-missing-menu-icon"
        compare(button.iconName, "punchi-missing-menu-icon")
        compare(button.fallbackIconName, "start-here-kde")
        compare(button.Accessible.name, "Punchi menu")
    }
    function test_panelFloatingAndMaterialModesChangeTheSurface(): void {
        const view = createTemporaryObject(fixture, test)
        const surface = findChild(view, "topBarSurface")
        verify(surface !== null)
        view.visibilityMode = "reserve"
        view.floatingMode = "none"
        tryCompare(surface, "x", 0)
        compare(surface.y, 0)
        compare(surface.width, view.width)
        compare(surface.height, view.barHeight)
        compare(surface.radius, 0)
        view.floatingMode = "panel"
        view.contact = false
        tryCompare(surface, "x", view.edgeMargin)
        verify(surface.radius > 0)
        view.contact = true
        tryCompare(surface, "x", 0)
        view.contact = false
        tryCompare(surface, "x", view.edgeMargin)
        view.opacityMode = "translucent"
        tryVerify(() => surface.color.a < 0.95)
        view.opacityMode = "opaque"
        tryVerify(() => Math.abs(surface.color.a - 1.0) < 0.001)
    }
    function test_floatingAttachOnContactControlsPanelAttachment(): void {
        const view = createTemporaryObject(reducedMotionFixture, test)
        const surface = findChild(view, "topBarSurface")
        verify(surface !== null)
        view.visibilityMode = "reserve"
        view.floatingMode = "panel"
        view.floatingAttachOnContact = false
        view.contact = true
        wait(0)
        compare(surface.x, view.edgeMargin)
        compare(surface.width, view.width - view.edgeMargin * 2)
        verify(surface.radius > 0)

        view.floatingAttachOnContact = true
        wait(0)
        compare(surface.x, 0)
        compare(surface.width, view.width)
        compare(surface.height, view.barHeight)
        compare(surface.radius, 0)
    }
    function test_reducedMotionDisablesTheBarHoverFade(): void {
        const view = createTemporaryObject(fixture, test)
        verify(findChild(view, "punchiMenuButton").motionEnabled)
        const reduced = createTemporaryObject(reducedMotionFixture, test)
        compare(findChild(reduced, "punchiMenuButton").motionEnabled, false)
        compare(findChild(reduced, "topBarClock").motionEnabled, false)
    }
    function test_narrowBarKeepsActionsAndFullClockName(): void {
        const view = createTemporaryObject(narrowFixture, test)
        compare(view.showLabels, false)
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        // Existing regional profiles retain the original narrow-bar presentation.
        compare(view.showDate, false)
        compare(clock.text, view.timeText)
        verify(clock.Accessible.name.length > view.clockTimeOnlyText.length)
        verify(findChild(view, "topBarSearch") !== null)
        verify(findChild(view, "topBarQuickControls") !== null)
        // A long named date at the same width cannot keep any date: only the
        // time remains, and the full value stays in the accessible name.
        view.clockTimeFormat = "24h-seconds"
        view.clockDateFormat = "named-long"
        view.width = 240
        wait(50)
        compare(view.showDate, false)
        compare(clock.text, view.clockTimeOnlyText)
        verify(clock.Accessible.name.length > view.clockTimeOnlyText.length)
    }

    function test_clockFallsBackFromFullDateToBriefToTime(): void {
        const view = createTemporaryObject(fixture, test, {
            clockTimeFormat: "24h-seconds", clockDateFormat: "named-long"
        })
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        verify(view.clockFullTextWidth > view.clockBriefTextWidth)
        // Centre the text budget between the full and brief forms: the full
        // date no longer fits and the brief date does.
        const target = (view.clockFullTextWidth + view.clockBriefTextWidth) / 2
        // The menu label disappears below the wide-bar threshold, which frees
        // more room than the first adjustment assumes; settle below it first.
        view.width = 400
        wait(50)
        view.width += target - view.clockAvailableTextWidth
        wait(50)
        compare(view.clockText, view.clockBriefText)
        compare(view.showDate, true)
        // Shrink just below the brief form: only the time fits.
        view.width -= view.clockAvailableTextWidth - view.clockBriefTextWidth + 4
        wait(50)
        compare(view.clockText, view.clockTimeOnlyText)
        compare(view.showDate, false)
        verify(clock.Accessible.name.length > view.clockTimeOnlyText.length)
        compare(findChild(clock, "topBarClockTooltip").text, view.clockFullText)
    }

    function test_clockSecondsAndCustomFormatsFollowTheInjectedTime(): void {
        const view = createTemporaryObject(fixture, test, {
            clockTimeFormat: "24h-seconds", clockDateFormat: "hidden"
        })
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        view.now = new Date(2026, 11, 3, 9, 8, 7)
        wait(0)
        compare(clock.text, "09:08:07")
        compare(view.showDate, false)
        verify(clock.Accessible.name.indexOf("9:08:07") >= 0
            || clock.Accessible.name.indexOf("09:08:07") >= 0)
        view.clockDateFormat = "named-long"
        wait(0)
        compare(clock.text, "09:08:07  ·  " + view.dateText)
        view.clockDateFormat = "hidden"
        wait(0)
        compare(clock.text, "09:08:07")
    }

    function test_clockFitsTheFloatingBar(): void {
        const view = createTemporaryObject(fixture, test, {
            clockTimeFormat: "24h-seconds", clockDateFormat: "named-long",
            floatingMode: "panel", width: 420
        })
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        wait(0)
        view.width += view.clockFullTextWidth + 1 - view.clockAvailableTextWidth
        wait(50)
        verify(clock.x + clock.width <= clock.parent.width + 0.5,
            "The clock must fit inside the floating bar row")
        const clockTip = findChild(clock, "topBarClockTooltip")
        compare(clockTip.text, view.clockFullText)
        verify(clockTip.text.indexOf(view.timeText) >= 0)
    }

    function test_clockSecondsDoNotMoveTheActionsBeforeIt(): void {
        const view = createTemporaryObject(fixture, test, {clockTimeFormat: "24h-seconds"})
        const search = findChild(view, "topBarSearch")
        const quick = findChild(view, "topBarQuickControls")
        const clock = findChild(view, "topBarClock")
        verify(search !== null && quick !== null && clock !== null)
        view.now = new Date(2026, 11, 3, 9, 8, 7)
        wait(0)
        const searchX = search.x
        const quickX = quick.x
        const clockWidth = clock.width
        view.now = new Date(2026, 11, 3, 9, 8, 11)
        wait(0)
        compare(search.x, searchX)
        compare(quick.x, quickX)
        compare(clock.width, clockWidth)
    }

    function test_clockCrossesMidnightWithTheInjectedDate(): void {
        const view = createTemporaryObject(fixture, test, {
            clockTimeFormat: "24h-seconds", clockDateFormat: "numeric-long"
        })
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        view.now = new Date(2026, 11, 3, 23, 59, 59)
        wait(0)
        compare(clock.text, "23:59:59  ·  " + view.dateText)
        view.now = new Date(2026, 11, 4, 0, 0, 0)
        wait(0)
        compare(clock.text, "00:00:00  ·  " + view.dateText)
        compare(view.now.getDate(), 4)
        view.openCalendar()
        const calendar = findChild(view, "topBarCalendar")
        compare(calendar.displayedMonth, 11)
        compare(calendar.displayedYear, 2026)
    }

    function test_clockOpensTheCalendarByKeyboard(): void {
        const view = createTemporaryObject(fixture, test)
        const clock = findChild(view, "topBarClock")
        const calendarPopup = findChild(view, "topBarCalendarPopup")
        verify(clock !== null && calendarPopup !== null)
        for (const width of [1280, 360, 240]) {
            view.width = width
            wait(0)
            clock.forceActiveFocus(Qt.TabFocusReason)
            verify(clock.activeFocus)
            keyClick(Qt.Key_Space)
            tryCompare(calendarPopup, "visible", true)
            keyClick(Qt.Key_Escape)
            tryCompare(calendarPopup, "visible", false)
            tryCompare(clock, "activeFocus", true)
        }
    }
    function test_menuPopupOpensAndDispatchesCompactAction(): void {
        const view = createTemporaryObject(fixture, test)
        const menuPopup = findChild(view, "topBarMenuPopup")
        verify(menuPopup !== null)
        const spy = createTemporaryObject(spyComponent, test)
        spy.target = view
        spy.signalName = "aboutRequested"
        view.openMenu()
        tryCompare(menuPopup, "visible", true)
        const about = findChild(view, "topBarAbout")
        verify(about !== null)
        compare(about.Accessible.name, "About This Computer…")
        about.clicked()
        compare(spy.count, 1)
        tryCompare(menuPopup, "visible", false)
    }
    function test_closingMenuResetsRecentAndReopensAtMainLevel(): void {
        const view = createTemporaryObject(fixture, test)
        view.recentFiles = {available: true, count: 0, documents: null}
        view.openMenu()
        const menuPopup = findChild(view, "topBarMenuPopup")
        tryCompare(menuPopup, "visible", true)
        const content = findChild(view, "topBarMenuContent")
        const recentRow = findChild(content, "topBarRecentItems")
        verify(content !== null && recentRow !== null)
        const initialX = menuPopup.x
        recentRow.clicked()
        compare(content.recentOpen, true)
        verify(content.lateralRecent)
        verify(findChild(content, "topBarMenuMainRows").visible)
        tryCompare(findChild(content, "topBarRecentEmpty"), "visible", true)
        verify(view.submenuRegion.x >= view.popupRegion.x + view.popupRegion.width)
        verify(view.submenuRegion.x + view.submenuRegion.width <= view.width)
        compare(menuPopup.x, initialX)
        view.closePopups()
        tryCompare(content, "recentOpen", false)
        view.openMenu()
        tryCompare(content, "recentOpen", false)
        verify(findChild(content, "topBarMenuMainRows") !== null)
        // Direct menu -> control centre also resets the submenu.
        recentRow.clicked()
        compare(content.recentOpen, true)
        view.openQuickControls()
        tryCompare(content, "recentOpen", false)
        tryCompare(findChild(view, "topBarQuickControlsPopup"), "visible", true)
        compare(menuPopup.visible, false)
        view.closePopups()
        view.openMenu()
        tryCompare(menuPopup, "visible", true)
        recentRow.clicked()
        compare(content.recentOpen, true)
        verify(!findChild(content, "topBarRecentBack").visible)
        tryCompare(findChild(content, "topBarRecentSubmenu"), "activeFocus", true)
        keyClick(Qt.Key_Escape)
        tryCompare(content, "recentOpen", false)
        verify(menuPopup.visible)
        tryCompare(recentRow, "activeFocus", true)
        keyClick(Qt.Key_Escape)
        tryCompare(menuPopup, "visible", false)
        compare(content.recentOpen, false)
        view.openMenu()
        tryCompare(content, "recentOpen", false)
    }
    function test_onlyOnePopupIsOpenAndEscapePolicyIsSet(): void {
        const view = createTemporaryObject(fixture, test)
        const menuPopup = findChild(view, "topBarMenuPopup")
        const calendarPopup = findChild(view, "topBarCalendarPopup")
        const controlsPopup = findChild(view, "topBarQuickControlsPopup")
        verify(menuPopup !== null && calendarPopup !== null && controlsPopup !== null)
        view.openMenu()
        tryCompare(menuPopup, "visible", true)
        view.openCalendar()
        tryCompare(menuPopup, "visible", false)
        tryCompare(calendarPopup, "visible", true)
        compare(calendarPopup.closePolicy & Popup.CloseOnEscape, Popup.CloseOnEscape)
        compare(calendarPopup.closePolicy & Popup.CloseOnPressOutside, Popup.CloseOnPressOutside)
        view.openQuickControls()
        tryCompare(calendarPopup, "visible", false)
        tryCompare(controlsPopup, "visible", true)
        view.closePopups()
        tryCompare(controlsPopup, "visible", false)
        compare(view.popupOpen, false)
    }
    function test_popupsClearTheStyleBackgroundForTheBalloonSurface(): void {
        const view = createTemporaryObject(fixture, test)
        for (const name of ["topBarMenuPopup", "topBarQuickControlsPopup", "topBarCalendarPopup"]) {
            const popup = findChild(view, name)
            verify(popup !== null, name)
            compare(popup.background, null, name)
        }
    }
    function test_escapeAndOutsideClickCloseThePopupAndRestoreFocus(): void {
        const view = createTemporaryObject(fixture, test)
        const popup = findChild(view, "topBarQuickControlsPopup")
        const button = findChild(view, "topBarQuickControls")
        verify(popup !== null && button !== null)
        view.openQuickControls()
        tryCompare(popup, "visible", true)
        keyClick(Qt.Key_Escape)
        tryCompare(popup, "visible", false)
        compare(view.popupOpen, false)
        tryCompare(button, "activeFocus", true)
        view.openQuickControls()
        tryCompare(popup, "visible", true)
        // A press on the bar outside the card follows the same close policy.
        mouseClick(view, 8, view.height - 8)
        tryCompare(popup, "visible", false)
        compare(view.popupOpen, false)
        tryCompare(button, "activeFocus", true)
    }
    function test_quickControlsAlignToTheRightOfTheirTrigger(): void {
        const view = createTemporaryObject(fixture, test)
        const popup = findChild(view, "topBarQuickControlsPopup")
        const button = findChild(view, "topBarQuickControls")
        verify(popup !== null && button !== null)
        view.openQuickControls()
        tryCompare(popup, "visible", true)
        fuzzyCompare(popup.x + popup.width, view.width - popup.screenMargin, 2)
        verify(popup.x > button.mapToItem(view, 0, 0).x - popup.width,
            "the control center reaches past its trigger toward the right edge")
        verify(popup.x > view.width / 2 - popup.width,
            "the control center opens toward the right, not the left edge")
    }
    function test_popupRegionStaysInsideThePanelWindow(): void {
        const view = createTemporaryObject(narrowFixture, test)
        const calendarPopup = findChild(view, "topBarCalendarPopup")
        verify(calendarPopup !== null)
        view.openCalendar()
        tryCompare(calendarPopup, "visible", true)
        verify(view.popupRegion.width > 0)
        verify(view.popupRegion.height > 0)
        verify(view.popupRegion.x >= 0)
        verify(view.popupRegion.x + view.popupRegion.width <= view.width)
        verify(view.popupRegion.y >= 0)
        verify(view.popupRegion.y + view.popupRegion.height <= view.height)
        const menuPopup = findChild(view, "topBarMenuPopup")
        verify(menuPopup !== null)
        view.openMenu()
        tryCompare(menuPopup, "visible", true)
        verify(menuPopup.x >= 0)
        verify(menuPopup.x + menuPopup.width <= view.width)
    }
    function test_calendarStartsOnTheCurrentMonthAndNavigates(): void {
        const calendar = createTemporaryObject(calendarFixture, test)
        compare(calendar.displayedYear, 2026)
        compare(calendar.displayedMonth, 10)
        calendar.openCurrentMonth()
        calendar.showNextMonth()
        compare(calendar.displayedMonth, 11)
        calendar.showNextMonth()
        compare(calendar.displayedYear, 2027)
        compare(calendar.displayedMonth, 0)
        calendar.showPreviousMonth()
        compare(calendar.displayedYear, 2026)
        compare(calendar.displayedMonth, 11)
        calendar.showPreviousMonth()
        compare(calendar.displayedMonth, 10)
        calendar.showNextMonth()
        calendar.openCurrentMonth()
        compare(calendar.displayedYear, 2026)
        compare(calendar.displayedMonth, 10)
        const monthLabel = findChild(calendar, "topBarCalendarMonth")
        verify(monthLabel !== null)
        // Pin both locales: the CI host is not Spanish, and the assertion
        // must observe the locale-aware month name, not the host language.
        calendar.locale = Qt.locale("es_CL")
        verify(monthLabel.text.indexOf("noviembre") >= 0)
        calendar.locale = Qt.locale("en_US")
        verify(monthLabel.text.indexOf("November") >= 0)
        verify(findChild(calendar, "topBarCalendarGrid") !== null)
        compare(calendar.cells.length, 42)
        calendar.locale = Qt.locale("en_US")
        compare(calendar.locale.firstDayOfWeek % 7, 0)
        compare(calendar.cells[0].getDate(), 1)
        calendar.locale = Qt.locale("es_CL")
        compare(calendar.firstWeekday, calendar.locale.firstDayOfWeek % 7)
        compare(calendar.cells[0].getDate(), 26)
        compare(calendar.cells[0].getMonth(), 9)
        verify(findChild(calendar, "topBarCalendarToday") !== null)
    }
    function test_calendarShowsIsoWeekNumbersAcrossLocales(): void {
        const calendar = createTemporaryObject(calendarFixture, test, {
            now: new Date(2026, 11, 7, 12, 0)
        })
        verify(calendar !== null)
        verify(findChild(calendar, "topBarCalendarWeekHeader") !== null)
        verify(findChild(calendar, "topBarCalendarWeekColumn") !== null)
        compare(calendar.isoWeekNumber(new Date(2026, 0, 1)), 1)
        compare(calendar.isoWeekNumber(new Date(2025, 11, 29)), 1)
        compare(calendar.isoWeekNumber(new Date(2026, 11, 7)), 50)
        compare(calendar.isoWeekNumber(new Date(2026, 11, 28)), 53)
        for (const locName of ["es_CL", "en_US"]) {
            calendar.locale = Qt.locale(locName)
            wait(0)
            compare(findChild(calendar, "topBarCalendarWeekNumber-0").text, "49")
            compare(findChild(calendar, "topBarCalendarWeekNumber-1").text, "50")
            compare(findChild(calendar, "topBarCalendarWeekNumber-4").text, "53")
            compare(findChild(calendar, "topBarCalendarWeekNumber-5").text, "1")
        }
    }
    function test_clockFollowsTheInjectedTime(): void {
        const view = createTemporaryObject(fixture, test)
        const clock = findChild(view, "topBarClock")
        verify(clock !== null)
        view.now = new Date(2026, 10, 27, 23, 59)
        compare(clock.text, view.timeText + "  ·  " + view.dateText)
        compare(view.showDate, true)
        verify(view.timeText.length > 0)
        verify(view.dateText.length > 0)
    }
    function test_popupsLoadLazilyAndReleaseAfterClosing(): void {
        const view = createTemporaryObject(fixture, test)
        verify(view !== null)
        compare(findChild(view, "topBarMenuContent"), null)
        compare(findChild(view, "topBarControlsCard"), null)
        compare(findChild(view, "topBarClockBalloon"), null)
        compare(findChild(view, "topBarCalendar"), null)

        view.openQuickControls()
        const controls = findChild(view, "topBarQuickControlsPopup")
        tryCompare(controls, "visible", true)
        verify(findChild(view, "topBarControlsCard") !== null)

        view.openMenu()
        const menu = findChild(view, "topBarMenuPopup")
        tryCompare(menu, "visible", true)
        verify(findChild(view, "topBarMenuContent") !== null)

        view.openCalendar()
        const calendar = findChild(view, "topBarCalendarPopup")
        tryCompare(calendar, "visible", true)
        verify(findChild(view, "topBarClockBalloon") !== null)

        view.closePopups()
        tryCompare(menu, "visible", false)
        tryCompare(controls, "visible", false)
        tryCompare(calendar, "visible", false)
        tryVerify(function() {
            return findChild(view, "topBarMenuContent") === null
                && findChild(view, "topBarControlsCard") === null
                && findChild(view, "topBarClockBalloon") === null
        }, 2500, "closed popups must release their content trees")
    }

    function test_desktopPeekUsesMonochromeSymbolicIconAndBalloonWidthIsBounded(): void {
        const view = createTemporaryObject(fixture, test)
        const peekBtn = findChild(view, "topBarDesktopPeek")
        verify(peekBtn !== null)
        compare(peekBtn.iconName, "user-desktop-symbolic")
        compare(peekBtn.fallbackIconName, "user-desktop")
        compare(peekBtn.monochromeIcon, true)
        compare(peekBtn.iconSize, view.effectiveIconSize)

        const calendarPopup = findChild(view, "topBarCalendarPopup")
        verify(calendarPopup !== null)
        view.width = 3440
        wait(0)
        verify(calendarPopup.preferredWidth <= Kirigami.Units.gridUnit * 39 + 1)
        view.width = 600
        wait(0)
        verify(calendarPopup.preferredWidth <= calendarPopup.boundsWidth + 1)

        // Resizing/rescaling the screen must keep the centered clock popup aligned with the clock trigger.
        view.width = 1920
        wait(0)
        view.width = 1371
        wait(0)
        const clock = findChild(view, "topBarClock")
        const clockCenter = clock.mapToItem(view, clock.width / 2, 0).x
        fuzzyCompare(calendarPopup.anchorCenterX, clockCenter, 1.5)
    }
}
