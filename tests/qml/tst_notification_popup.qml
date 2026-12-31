// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/topbar"

TestCase {
    id: test
    name: "PunchiNotificationPopupCard"
    when: windowShown
    visible: true
    width: 480
    height: 420

    Component {
        id: cardFixture
        PunchiNotificationPopupCard {
            width: 352
        }
    }

    function test_actionsAndDefaultBodyClickAndIcons() {
        const card = createTemporaryObject(cardFixture, test, {
            hasTopTail: true,
            reducedMotion: true,
            entryData: {
                id: 7,
                appName: "setroubleshoot",
                appIcon: "file:///usr/share/icons/hicolor/scalable/apps/setroubleshoot_icon.svg",
                appIconIsFile: true,
                hasDefaultAction: true,
                summary: "SELinux Alert",
                body: "AVC denial detected",
                urgency: 2,
                actions: [
                    {key: "dismiss", label: "Dismiss"},
                    {key: "show", label: "Show"}
                ]
            }
        })
        verify(card !== null)
        // Actions start hidden at rest and reveal on hover.
        compare(card.actionsRevealed, false)
        const flick = findChild(card, "fallbackPopupActionsFlick-7")
        verify(flick !== null)
        compare(flick.enabled, false)

        card.forceRevealActions = true
        waitForRendering(card)
        compare(card.actionsRevealed, true)

        const dismissBtn = findChild(card, "fallbackPopupAction-7-dismiss")
        const showBtn = findChild(card, "fallbackPopupAction-7-show")
        const bodyClick = findChild(card, "fallbackPopupBodyClick-7")
        const icon = findChild(card, "fallbackPopupIcon-7")
        const criticalBar = findChild(card, "fallbackPopupCriticalBar-7")
        verify(dismissBtn !== null && showBtn !== null && bodyClick !== null && icon !== null)
        verify(criticalBar !== null && criticalBar.visible === true)
        compare(criticalBar.width, 4)
        verify(criticalBar.y >= card.topTailHeight + card.balloonMetrics.cornerRadius - 1,
            "Critical bar overlaps top tail or corner: y=" + criticalBar.y)
        compare(icon.isMask, false)
        compare(bodyClick.enabled, true)

        // Trailing-aligned single-row actions keep [Dismiss] before [Show] in LTR.
        const dismissOrigin = dismissBtn.mapToItem(card, 0, 0)
        const showOrigin = showBtn.mapToItem(card, 0, 0)
        verify(dismissOrigin.x < showOrigin.x, "Expected Dismiss before Show in LTR")
        verify(showOrigin.x + showBtn.width > card.width * 0.65,
            "Expected trailing-aligned actions on right edge, got x+w=" + (showOrigin.x + showBtn.width))

        const spy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "actionRequested" }', test)
        spy.target = card
        showBtn.clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], 7)
        compare(spy.signalArguments[0][1], "show")

        bodyClick.clicked(null)
        compare(spy.count, 2)
        compare(spy.signalArguments[1][1], "default")

        // Empty appIcon falls back to symbolic bell with mask tinting.
        card.forceRevealActions = false
        card.entryData = {
            id: 8,
            appName: "Plain",
            appIcon: "",
            appIconIsFile: false,
            hasDefaultAction: false,
            summary: "Hello",
            body: "World",
            urgency: 1,
            actions: []
        }
        const bell = findChild(card, "fallbackPopupIcon-8")
        const noBodyClick = findChild(card, "fallbackPopupBodyClick-8")
        verify(bell !== null && noBodyClick !== null)
        compare(bell.isMask, true)
        compare(noBodyClick.enabled, false)
    }

    function test_configureGearDefaultFallbackAndTimeoutBar() {
        const now = Date.now()
        const card = createTemporaryObject(cardFixture, test, {
            hasTopTail: true,
            reducedMotion: false,
            entryData: {
                id: 51,
                appName: "Updater",
                appIcon: "",
                appIconIsFile: false,
                hasDefaultAction: true,
                defaultActionLabel: "Open",
                hasConfigureAction: true,
                configureActionLabel: "",
                summary: "   ",
                body: "   ",
                urgency: 1,
                actions: [],
                timeoutTotalMs: 5000,
                updatedMs: now,
                expiresAtMs: now + 2500,
                hoverPaused: false,
                pausedRemainingMs: 0
            }
        })
        verify(card !== null)
        waitForRendering(card)

        // Whitespace-only summary/body counts as empty, so lone default keeps a fallback button.
        compare(card.hasTextContent, false)
        compare(card.displayActions.length, 1)
        compare(card.displayActions[0].key, "default")
        compare(card.displayActions[0].label, "Open")

        const gear = findChild(card, "fallbackPopupConfigure-51")
        const timeoutBar = findChild(card, "fallbackPopupTimeoutBar-51")
        verify(gear !== null && gear.visible === true)
        compare(gear.Accessible.name, qsTr("Configure"))
        verify(timeoutBar !== null && timeoutBar.visible === true)
        verify(timeoutBar.y >= card.topTailHeight, "Timeout bar overlaps speech tail")
        verify(card.timeoutProgress > 0 && card.timeoutProgress < 0.75,
            "Expected accurate remaining timeout fraction, got " + card.timeoutProgress)

        const spy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "actionRequested" }', test)
        spy.target = card
        gear.clicked()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][1], "settings")

        // Hover pause freezes the progress bar at pausedRemainingMs / timeoutTotalMs.
        card.entryData = {
            id: 51,
            appName: "Updater",
            appIcon: "",
            appIconIsFile: false,
            hasDefaultAction: true,
            defaultActionLabel: "Open",
            hasConfigureAction: true,
            configureActionLabel: "Settings",
            summary: "Update ready",
            body: "Click to view",
            urgency: 1,
            actions: [],
            timeoutTotalMs: 5000,
            updatedMs: now + 100,
            expiresAtMs: 0,
            hoverPaused: true,
            pausedRemainingMs: 2500
        }
        compare(card.hasTextContent, true)
        compare(card.displayActions.length, 0)
        tryVerify(function() {
            return Math.abs(card.timeoutProgress - 0.5) < 0.01
        }, 500, "Expected frozen 0.5 progress, got " + card.timeoutProgress)
        compare(gear.Accessible.name, "Settings")

        // Reduced motion hides the linear timeout bar.
        card.reducedMotion = true
        compare(timeoutBar.visible, false)
    }

    function test_reusedEmptyAndHiddenCardKeepsBodyClickGeometry() {
        const card = createTemporaryObject(cardFixture, test, {
            entryData: {
                id: 21,
                appName: "Empty",
                appIcon: "",
                appIconIsFile: false,
                hasDefaultAction: true,
                summary: "",
                body: "",
                urgency: 1,
                actions: []
            }
        })
        verify(card !== null)
        waitForRendering(card)
        compare(card.hasTextContent, false)

        const spy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "actionRequested" }', test)
        spy.target = card

        // Populate after initial empty render.
        card.entryData = {
            id: 21,
            appName: "Filled",
            appIcon: "",
            appIconIsFile: false,
            hasDefaultAction: true,
            summary: "Now visible",
            body: "Click body to open",
            urgency: 1,
            actions: []
        }
        waitForRendering(card)
        const textContainer = findChild(card, "fallbackPopupTextContainer-21")
        const bodyClick = findChild(card, "fallbackPopupBodyClick-21")
        verify(textContainer !== null && bodyClick !== null)
        compare(textContainer.visible, true)
        compare(bodyClick.enabled, true)
        verify(bodyClick.width > 0 && bodyClick.height > 0,
            "Expected non-zero bodyClick, got " + bodyClick.width + "x" + bodyClick.height)
        mouseClick(bodyClick, bodyClick.width / 2, bodyClick.height / 2)
        compare(spy.count, 1)
        compare(spy.signalArguments[0][1], "default")

        // Hide and show the same card instance.
        card.visible = false
        waitForRendering(card)
        card.visible = true
        waitForRendering(card)
        verify(bodyClick.width > 0 && bodyClick.height > 0,
            "Expected non-zero bodyClick after reshow, got " + bodyClick.width + "x" + bodyClick.height)
        mouseClick(bodyClick, bodyClick.width / 2, bodyClick.height / 2)
        compare(spy.count, 2)
        compare(spy.signalArguments[1][1], "default")
    }

    function verifyBoundedActions(rtl) {
        const longLabel = "X".repeat(128)
        const actions = [{key: "long", label: longLabel}]
        for (let i = 1; i < 16; ++i) {
            actions.push({key: "a" + i, label: "Action " + i})
        }
        const card = createTemporaryObject(cardFixture, test, {
            "LayoutMirroring.enabled": rtl,
            "LayoutMirroring.childrenInherit": true,
            reducedMotion: true,
            forceRevealActions: true,
            maxActionsHeight: 72,
            entryData: {
                id: rtl ? 32 : 31,
                appName: "ActionsTest",
                appIcon: "",
                appIconIsFile: false,
                hasDefaultAction: false,
                summary: "Many actions",
                body: "Testing clamped buttons and scroll",
                urgency: 1,
                actions: actions
            }
        })
        verify(card !== null)
        waitForRendering(card)

        const cid = rtl ? 32 : 31
        const flick = findChild(card, "fallbackPopupActionsFlick-" + cid)
        const flow = findChild(card, "fallbackPopupActionsFlow-" + cid)
        const scrollBar = findChild(card, "fallbackPopupActionsScrollBar-" + cid)
        const longBtn = findChild(card, "fallbackPopupAction-" + cid + "-long")
        const dismissBtn = findChild(card, "fallbackPopupDismiss-" + cid)
        verify(flick !== null && flow !== null && scrollBar !== null && longBtn !== null && dismissBtn !== null)

        verify(longBtn.width <= flick.availableFlowWidth + 1,
            "Long button overflowed flow: " + longBtn.width + " > " + flick.availableFlowWidth)
        verify(longBtn.labelTruncated === true, "Expected long button label to elide")
        compare(longBtn.Accessible.name, longLabel)
        verify(flick.height <= card.maxActionsHeight + 1,
            "Actions flick overflowed max height: " + flick.height + " > " + card.maxActionsHeight)
        verify(scrollBar.needed === true,
            "Expected scrollbar needed: ch=" + flick.contentHeight + " h=" + flick.height + " max=" + card.maxActionsHeight)

        const dismissOrigin = dismissBtn.mapToItem(card, 0, 0)
        verify(dismissOrigin.x >= -1 && dismissOrigin.x + dismissBtn.width <= card.width + 1,
            "Dismiss button escaped card bounds: x=" + dismissOrigin.x + " w=" + dismissBtn.width)

        const dismissSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "dismissRequested" }', test)
        dismissSpy.target = card
        dismissBtn.clicked()
        compare(dismissSpy.count, 1)
        compare(dismissSpy.signalArguments[0][0], cid)
    }

    function test_desktopEntryFallbackAndNoActionCard() {
        const card = createTemporaryObject(cardFixture, test, {
            entryData: {
                id: 41,
                appName: "Firefox",
                appIcon: "firefox",
                appIconIsFile: false,
                desktopEntry: "org.mozilla.firefox",
                hasDefaultAction: false,
                resident: false,
                summary: "Download finished",
                body: "archive.tar.gz",
                urgency: 1,
                actions: []
            }
        })
        verify(card !== null)
        waitForRendering(card)
        const bodyClick = findChild(card, "fallbackPopupBodyClick-41")
        const dismissBtn = findChild(card, "fallbackPopupDismiss-41")
        verify(bodyClick !== null && dismissBtn !== null)
        compare(bodyClick.enabled, true)
        compare(bodyClick.cursorShape, Qt.PointingHandCursor)

        const actionSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "actionRequested" }', test)
        actionSpy.target = card
        const appSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "activateApplicationRequested" }', test)
        appSpy.target = card
        const dismissSpy = createTemporaryQmlObject(
            'import QtTest; SignalSpy { signalName: "dismissRequested" }', test)
        dismissSpy.target = card

        mouseClick(bodyClick, bodyClick.width / 2, bodyClick.height / 2)
        compare(actionSpy.count, 0)
        compare(appSpy.count, 1)
        compare(appSpy.signalArguments[0][0], 41)
        compare(appSpy.signalArguments[0][1], "org.mozilla.firefox")
        compare(appSpy.signalArguments[0][2], "Firefox")
        compare(appSpy.signalArguments[0][3], "firefox")
        compare(appSpy.signalArguments[0][4], false)
        compare(appSpy.signalArguments[0][5], false)

        dismissBtn.clicked()
        compare(dismissSpy.count, 1)
        compare(appSpy.count, 1)

        // Without default action or desktopEntry, body click stays disabled.
        card.entryData = {
            id: 42,
            appName: "System",
            appIcon: "",
            appIconIsFile: false,
            desktopEntry: "",
            hasDefaultAction: false,
            summary: "Info",
            body: "Nothing to open",
            urgency: 1,
            actions: []
        }
        const inert = findChild(card, "fallbackPopupBodyClick-42")
        verify(inert !== null)
        compare(inert.enabled, false)
        compare(inert.cursorShape, Qt.ArrowCursor)
    }

    function test_longAndManyActionsStayBoundedInLtr() {
        verifyBoundedActions(false)
    }

    function test_longAndManyActionsStayBoundedInRtl() {
        verifyBoundedActions(true)
    }
}
