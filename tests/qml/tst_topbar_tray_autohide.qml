// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtTest
import "../../config"
import "../../components"
import "../../services"
import "../../modules/topbar"
import "../../modules/settings"
import "../../config/PunchiProfileDocument.js" as ProfileDocument
import "../../config/PunchiTrayAutoHidePolicy.js" as Policy
import "../../config/PunchiTrayItems.js" as TrayItems

TestCase {
    id: test
    name: "TopBarTrayAutoHidePolicy"
    when: windowShown
    visible: true
    width: 600
    height: 200

    Component { id: settingsFixture; PunchiShellSettings {} }
    Component {
        id: editFixture
        PunchiSettingsEditService {
            settings: PunchiShellSettings {}
        }
    }

    Component {
        id: controllerFixture
        PunchiTrayRevealController {
            enabled: true
            hasExpandableItems: true
            openDelayMs: 30
            closeDelayMs: 60
        }
    }
    Component {
        id: revealGroupFixture
        PunchiTopBarTrayRevealGroup {
            autoHideEnabled: true
            hasExpandableItems: true
            canReveal: true
            maxClipWidth: 300
            Rectangle {
                width: 96
                height: 28
            }
        }
    }

    Component {
        id: visibilityFixture
        PunchiPanelVisibilityController {
            autoHide: true
            reducedMotion: true
            hideDelay: 20
        }
    }
    Component {
        id: trayFixtureModel
        QtObject {
            property int activateCalls: 0
            property string lastActivatedKey: ""
            property ListModel allItems: ListModel {
                ListElement {
                    itemKey: ":1.10/SNI"
                    itemId: "spectacle"
                    title: "Spectacle"
                    toolTipTitle: "Spectacle"
                    toolTipText: "Recording screen"
                    iconSource: "spectacle"
                    overlayIconSource: ""
                    status: "Active"
                    needsAttention: false
                    hasMenu: true
                    itemIsMenu: false
                }
                ListElement {
                    itemKey: ":1.20/SNI"
                    itemId: "discord"
                    title: "Discord"
                    toolTipTitle: "Discord"
                    toolTipText: "Discord"
                    iconSource: "discord"
                    overlayIconSource: ""
                    status: "Active"
                    needsAttention: false
                    hasMenu: true
                    itemIsMenu: false
                }
                ListElement {
                    itemKey: ":1.30/SNI"
                    itemId: "steam"
                    title: "Steam"
                    toolTipTitle: "Steam"
                    toolTipText: "Steam"
                    iconSource: "steam"
                    overlayIconSource: ""
                    status: "NeedsAttention"
                    needsAttention: true
                    hasMenu: true
                    itemIsMenu: false
                }
            }
            function activate(key, x, y) {
                activateCalls += 1
                lastActivatedKey = key
            }
            function secondaryActivate(key, x, y) {}
            function contextMenu(key, x, y) {}
            function scroll(key, delta, horizontal) {}
        }
    }
    Component {
        id: fixedTrayStripFixture
        PunchiTopBarTrayStrip {
            autoHideEnabled: true
            filterMode: "fixed"
            showOverflowButton: true
            trayItemModes: ({ spectacle: "hidden", steam: "hidden" })
        }
    }
    Component {
        id: overflowContentFixture
        PunchiTopBarTrayOverflowContent {
            autoHideEnabled: true
            trayItemModes: ({ spectacle: "hidden", steam: "hidden" })
        }
    }

    Component {
        id: behaviorCardFixture
        PunchiTrayBehaviorSettingsCard {
            width: 640
            settings: PunchiShellSettings {}
        }
    }
    Component {
        id: topBarCardFixture
        PunchiTopBarSettingsCard {
            settings: PunchiShellSettings {}
        }
    }

    function test_settingsControlsApprovedCopyAndPreview() {
        const card = createTemporaryObject(behaviorCardFixture, test)
        const sw = findChild(card, "topBarTrayAutoHideEnabled")
        const note = findChild(card, "topBarTrayAutoHideHelpNote")
        const combo = findChild(card, "topBarTrayRevealAnimation")
        const preview = findChild(card, "topBarTrayAutoHidePreview")
        verify(sw !== null && note !== null && combo !== null && preview !== null)

        // The explanation and both examples precede opt-in. Only animation editing is disabled.
        compare(sw.checked, false)
        compare(note.visible, true)
        compare(combo.visible, true)
        verify(!combo.enabled)
        compare(preview.autoHideEnabled, false)
        verify(preview.visible)
        compare(card.title, "Tray behavior")
        compare(sw.Accessible.name, "Accordion mode")
        compare(sw.Accessible.description, note.text)
        verify(waitForRendering(card))
        const initialHeight = card.implicitHeight

        // Enable switch: note shows exact approved text, combo shows Elastic default.
        card.settings.topBarTrayAutoHideEnabled = true
        compare(sw.checked, true)
        compare(note.visible, true)
        compare(note.text, "Group icons to save space on the panel. Move the pointer over the arrow to reveal them.")
        compare(combo.visible, true)
        verify(combo.enabled)
        compare(combo.currentIndex, 0)
        compare(preview.autoHideEnabled, true)
        verify(preview.visible)
        verify(!findChild(preview, "trayPreviewRestGroup").visible)
        verify(findChild(preview, "trayAutoHidePreviewGroup").visible)
        verify(!findChild(preview, "trayPreviewRestPointer").visible)
        verify(findChild(preview, "trayPreviewPointer").visible)
        for (const name of ["trayPreviewRestCritical", "trayAutoHidePreviewCritical",
                            "trayPreviewRestChevron", "trayAutoHidePreviewChevron"])
            verify(findChild(preview, name).visible)

        // Switch animation via combo.
        combo.currentIndex = 3
        combo.activated(3)
        compare(card.settings.topBarTrayRevealAnimation, "slide-fade")
        compare(card.implicitHeight, initialHeight)
        card.settings.topBarTrayAutoHideEnabled = false
        verify(!combo.enabled && combo.visible && preview.visible)
        compare(combo.currentIndex, 3)
        compare(card.implicitHeight, initialHeight)

        // TopBarSettingsCard visibility tooltip.
        const topCard = createTemporaryObject(topBarCardFixture, test)
        const visCombo = findChild(topCard, "topBarVisibility")
        verify(visCombo !== null)
        compare(visCombo.ToolTip.text, "The panel stays visible while an important control is active, even if it is normally hidden.")
    }

    function test_chevronTooltipsAndNoPointerCursor() {
        const group = createTemporaryObject(revealGroupFixture, test)
        group.reducedMotion = true
        group.controller.openDelayMs = 20
        group.controller.closeDelayMs = 40

        const tooltip = findChild(group, "topBarTrayRevealChevronTooltip")
        verify(tooltip !== null)
        compare(tooltip.text, "Show more icons.")

        // Hovering chevron opens cleanly after 20 ms without tooltip interference.
        group.controller.chevronHovered = true
        tryCompare(group, "expanded", true, 200)

        // Keyboard-expanded tooltip vs pointer-hovered tooltip.
        group.controller.chevronHovered = false
        group.controller.openByKeyboard()
        compare(tooltip.text, "Press Escape to hide these icons.")

        // Chevron is hover-only on mouse -> must NOT have a PunchiPointerCursor.
        const cursorChild = findChild(group.chevronButton, "punchiPointerCursor")
        verify(cursorChild === null)
    }

    function test_dualMonitorIndependentCapacityAndLocalState() {
        // Two independent screens with different widths/scales share preferences
        // while keeping reveal state strictly local per screen.
        const screenA = createTemporaryObject(revealGroupFixture, test)
        const screenB = createTemporaryObject(revealGroupFixture, test)
        screenA.reducedMotion = true
        screenB.reducedMotion = true
        screenA.maxClipWidth = 420
        screenB.maxClipWidth = 120

        screenA.controller.openByKeyboard()
        verify(screenA.expanded)
        verify(!screenB.expanded)
        compare(screenB.clipWidth, 0)

        // Independent capacity calculation for 1920px (scale 1.0) vs 1280px (scale 1.5 -> ~853 logical px).
        const capFullHd = Policy.resolveBarCapacity(600, 120, 32, 160, "elastic", false, 32)
        const capScaled = Policy.resolveBarCapacity(220, 120, 32, 160, "elastic", false, 32)
        verify(capFullHd.canReveal && capFullHd.fitsAll)
        verify(capScaled.canReveal && !capScaled.fitsAll)
        verify(capScaled.maxRevealedWidth < capFullHd.maxRevealedWidth)
    }

    function test_passiveAppFollowsAccordionWithoutOverflowDuplicate() {
        const model = createTemporaryObject(trayFixtureModel, test)
        model.allItems.set(1, { itemId: "spotify", title: "Spotify", toolTipTitle: "Spotify", status: "Passive" })
        const strip = createTemporaryObject(fixedTrayStripFixture, test, {
            tray: model, filterMode: "expandable", showOverflowButton: false
        })
        const overflow = createTemporaryObject(overflowContentFixture, test, {tray: model})
        const row = findChild(overflow, "topBarTrayHiddenRow-spotify")
        verify(row !== null)
        tryCompare(strip, "visibleCount", 1)
        verify(strip.buttonForKey(":1.20/SNI") !== null)
        verify(!row.visible)
        model.allItems.setProperty(1, "status", "Active")
        compare(strip.visibleCount, 1)
        model.allItems.setProperty(1, "status", "Passive")
        compare(strip.visibleCount, 1)
        strip.autoHideEnabled = false
        overflow.autoHideEnabled = false
        tryCompare(strip, "visibleCount", 0)
        verify(row.visible)
    }

    function test_trayStripSafeDispatchAndCriticalNoOverflowDuplicate() {
        const model = createTemporaryObject(trayFixtureModel, test)
        const strip = createTemporaryObject(fixedTrayStripFixture, test)
        strip.tray = model
        strip.refreshCounts()

        // Spectacle is verified critical -> fixed even though set to hidden.
        // Discord is auto active -> expandable (not in fixed strip).
        // Steam is hidden + NeedsAttention -> stays in overflow.
        compare(strip.criticalCount, 1)
        compare(strip.visibleCount, 1)
        compare(strip.expandableCount, 1)
        compare(strip.hiddenCount, 1)
        verify(strip.hiddenNeedsAttention)

        const spectacleBtn = strip.buttonForKey(":1.10/SNI")
        verify(spectacleBtn !== null)
        verify(spectacleBtn.visible)

        // Overflow content must NOT duplicate Spectacle even though mode is hidden.
        const overflow = createTemporaryObject(overflowContentFixture, test)
        overflow.tray = model
        const spectacleRow = findChild(overflow, "topBarTrayHiddenRow-spectacle")
        const steamRow = findChild(overflow, "topBarTrayHiddenRow-steam")
        verify(spectacleRow !== null && !spectacleRow.visible)
        verify(steamRow !== null && steamRow.visible)

        // Safe press/release registration binding: if pressedItemKey differs
        // from live itemKey on click (slot replaced mid-press), do NOT dispatch.
        spectacleBtn.pressedItemKey = ":1.99/OTHER"
        spectacleBtn.clicked()
        compare(model.activateCalls, 0)

        // Valid click dispatches to the live registration.
        spectacleBtn.pressedItemKey = ":1.10/SNI"
        spectacleBtn.clicked()
        compare(model.activateCalls, 1)
        compare(model.lastActivatedKey, ":1.10/SNI")
    }

    function test_visibilityControllerCriticalHold() {
        const vc = createTemporaryObject(visibilityFixture, test)
        // Auto-hide hides cleanly when no interaction or critical hold is active.
        tryCompare(vc, "revealed", false, 200)
        tryCompare(vc, "surfaceVisible", false, 200)

        // Verified critical activity reveals immediately without pointer or popup.
        vc.criticalHold = true
        verify(vc.revealed)
        verify(vc.surfaceVisible)
        verify(!vc.pointerInside)
        verify(!vc.menuOpen)

        // Attempting to hide while criticalHold is active is ignored.
        vc.hide()
        verify(vc.revealed)
        verify(vc.surfaceVisible)

        // Clearing criticalHold resumes normal auto-hide with no stale hold.
        vc.criticalHold = false
        tryCompare(vc, "revealed", false, 250)
        tryCompare(vc, "surfaceVisible", false, 250)
    }

    function test_geometryCapacityAndElasticHeadroom() {
        // Elastic reserves 1.25x overshoot headroom; slide/fade/none use 1.0x.
        const elastic = Policy.resolveBarCapacity(400, 100, 32, 240, "elastic", false, 32)
        compare(elastic.remainingWidth, 268)
        compare(elastic.maxRevealedWidth, Math.floor(268 / 1.25))
        verify(elastic.canReveal)
        verify(!elastic.fitsAll)

        const slide = Policy.resolveBarCapacity(400, 100, 32, 240, "slide", false, 32)
        compare(slide.maxRevealedWidth, 268)
        verify(slide.fitsAll)

        // Reduced motion removes elastic overshoot headroom.
        const reduced = Policy.resolveBarCapacity(400, 100, 32, 240, "elastic", true, 32)
        compare(reduced.overshootFactor, 1.0)
        compare(reduced.maxRevealedWidth, 268)
        verify(reduced.fitsAll)

        // Narrow bar where mandatory fixed controls consume nearly all width:
        // expandable group cannot fit even 1 slot -> canReveal = false.
        const narrow = Policy.resolveBarCapacity(180, 140, 32, 96, "elastic", false, 32)
        verify(!narrow.canReveal)
        compare(narrow.maxItems, 0)
    }

    function test_revealControllerStateMachine() {
        const ctrl = createTemporaryObject(controllerFixture, test)
        let popupCloseCalls = 0
        let focusChevronCalls = 0
        ctrl.closePopupRequested.connect(() => { popupCloseCalls += 1 })
        ctrl.focusChevronRequested.connect(() => { focusChevronCalls += 1 })

        compare(ctrl.state, "collapsed")
        verify(!ctrl.expanded)

        // Hover enters openingDelay, then expands.
        ctrl.chevronHovered = true
        compare(ctrl.state, "openingDelay")
        tryCompare(ctrl, "expanded", true, 250)
        ctrl.revealProgress = 1.0
        compare(ctrl.state, "expanded")

        // Moving pointer from chevron into revealed content keeps it open.
        ctrl.contentHovered = true
        ctrl.chevronHovered = false
        compare(ctrl.state, "expanded")

        // Leaving starts closingDelay; re-entering cancels close.
        ctrl.contentHovered = false
        compare(ctrl.state, "closingDelay")
        ctrl.chevronHovered = true
        compare(ctrl.state, "expanded")

        // Escape with popupOpen dismisses popup first, keeping group open.
        ctrl.popupOpen = true
        verify(ctrl.handleEscape())
        compare(popupCloseCalls, 1)
        verify(ctrl.expanded)

        // Second Escape collapses group and suppresses immediate reopen while
        // pointer remains stationary over chevron.
        ctrl.popupOpen = false
        verify(ctrl.handleEscape())
        verify(!ctrl.expanded)
        compare(focusChevronCalls, 1)
        verify(ctrl.escapeSuppressed)
        compare(ctrl.state, "contracting")
        ctrl.revealProgress = 0.0
        compare(ctrl.state, "collapsed")

        // Leaving clears suppression; re-entering mid-contraction reverses immediately.
        ctrl.chevronHovered = false
        verify(!ctrl.escapeSuppressed)
        ctrl.revealProgress = 0.4
        ctrl.chevronHovered = true
        verify(ctrl.expanded)

        // Direct touch latches open; outside touch dismisses.
        ctrl.chevronHovered = false
        ctrl.reset()
        ctrl.openByTouch()
        verify(ctrl.expanded)
        verify(ctrl.touchLatched)
        ctrl.dismissFromOutsideTouch()
        verify(!ctrl.expanded)
        verify(!ctrl.touchLatched)

        // Disabling stops timers and resets cleanly.
        ctrl.openByKeyboard()
        verify(ctrl.expanded)
        ctrl.enabled = false
        verify(!ctrl.expanded)
        compare(ctrl.state, "collapsed")
    }

    function test_elasticHoverOvershootsThenClosesWithoutBounce() {
        const group = createTemporaryObject(revealGroupFixture, test)
        group.controller.openDelayMs = 0
        group.controller.closeDelayMs = 0
        verify(group.animate)
        let peak = 0
        let travel = 0
        group.revealedContainer.parent.xChanged.connect(function() {
            const left = group.revealedContainer.mapToItem(group.chevronButton, 0, 0).x
            travel = Math.max(travel, -left - group.gapWidth)
        })
        let minimum = 1
        group.revealProgressChanged.connect(function() {
            if (group.expanded)
                peak = Math.max(peak, group.revealProgress)
            else
                minimum = Math.min(minimum, group.revealProgress)
        })
        for (let i = 0; i < 2; ++i) {
            peak = 0
            travel = 0
            group.controller.chevronHovered = true
            tryVerify(() => peak > 1.15)
            tryCompare(group, "revealProgress", 1)
            verify(travel > group.contentWidth * 1.15)
            verify(peak <= Policy.overshootFactorForAnimation("elastic", false))
            group.controller.chevronHovered = false
            tryCompare(group, "revealProgress", 0)
            verify(minimum >= 0)
        }

        group.controller.chevronHovered = true
        tryVerify(() => group.revealProgress > 0.2)
        group.controller.chevronHovered = false
        tryVerify(() => !group.expanded && group.revealProgress > 0)
        group.controller.chevronHovered = true
        tryCompare(group, "expanded", true)
        group.reducedMotion = true
        compare(group.revealProgress, 1)
    }

    function test_revealGroupMotionModesAndZeroMouseLatch() {
        const group = createTemporaryObject(revealGroupFixture, test)
        group.reducedMotion = true
        group.controller.openDelayMs = 10
        group.controller.closeDelayMs = 20

        // Clicking the chevron with a mouse MUST NOT open, pin, or latch.
        verify(!group.expanded)
        mouseClick(group.chevronButton)
        verify(!group.expanded)

        // Keyboard Space opens cleanly; reduced motion settles immediately.
        group.controller.openByKeyboard()
        verify(group.expanded)
        compare(group.revealProgress, 1.0)
        compare(group.clipWidth, 96)
        compare(group.contentOpacity, 1.0)

        // Mouse clicking chevron while open MUST NOT collapse or change state.
        mouseClick(group.chevronButton)
        verify(group.expanded)

        // Verify all 5 animation modes settle cleanly under reduced motion.
        for (const mode of ["elastic", "slide", "fade", "slide-fade", "none"]) {
            group.animationMode = mode
            compare(group.effectiveAnimationMode, mode)
            group.controller.reset()
            compare(group.clipWidth, 0)
            group.controller.openByKeyboard()
            compare(group.clipWidth, 96)
            compare(group.contentOpacity, 1.0)
        }
    }

    function test_persistenceDefaultsRoundTripAndDraftEdit() {
        const s = createTemporaryObject(settingsFixture, test)
        compare(s.topBarTrayAutoHideEnabled, false)
        compare(s.topBarTrayRevealAnimation, "elastic")

        // Preserves per-item tray modes when toggling auto-hide.
        s.setTopBarTrayItemMode("discord", "shown")
        s.setTopBarTrayItemMode("steam", "hidden")
        s.topBarTrayAutoHideEnabled = true
        s.topBarTrayRevealAnimation = "slide-fade"
        compare(s.topBarTrayItemModes.discord, "shown")
        compare(s.topBarTrayItemModes.steam, "hidden")

        // Invalid animation falls back to elastic.
        s.topBarTrayRevealAnimation = "invalid-mode"
        compare(s.topBarTrayRevealAnimation, "elastic")

        // Round-trip through ProfileDocument serialize/parse.
        s.topBarTrayRevealAnimation = "fade"
        const serialized = ProfileDocument.serialize(s.snapshot())
        const parsed = ProfileDocument.parse(serialized)
        verify(parsed.ok)
        compare(parsed.profile.topBarTrayAutoHideEnabled, true)
        compare(parsed.profile.topBarTrayRevealAnimation, "fade")

        // Invalid document values are rejected by ProfileDocument.validate.
        const badAnim = JSON.parse(JSON.stringify(s.snapshot()))
        badAnim.topBarTrayRevealAnimation = "spring"
        compare(ProfileDocument.validate(badAnim), "invalid-field")

        const badBool = JSON.parse(JSON.stringify(s.snapshot()))
        badBool.topBarTrayAutoHideEnabled = "yes"
        compare(ProfileDocument.validate(badBool), "invalid-field")

        // Older profile without the new fields restores OFF + elastic cleanly.
        const legacy = createTemporaryObject(settingsFixture, test)
        legacy.topBarTrayAutoHideEnabled = true
        legacy.topBarTrayRevealAnimation = "none"
        verify(legacy.restore({ version: 20, topBarEnabled: true }))
        compare(legacy.topBarTrayAutoHideEnabled, false)
        compare(legacy.topBarTrayRevealAnimation, "elastic")

        // Draft edit service: cancel discards draft, apply commits, reset restores defaults.
        const editor = createTemporaryObject(editFixture, test)
        editor.begin()
        editor.draft.topBarTrayAutoHideEnabled = true
        editor.draft.topBarTrayRevealAnimation = "slide"
        verify(editor.dirty)
        compare(editor.settings.topBarTrayAutoHideEnabled, false)
        editor.cancel()
        compare(editor.settings.topBarTrayAutoHideEnabled, false)
        compare(editor.settings.topBarTrayRevealAnimation, "elastic")

        editor.begin()
        editor.draft.topBarTrayAutoHideEnabled = true
        editor.draft.topBarTrayRevealAnimation = "slide"
        editor.apply()
        compare(editor.settings.topBarTrayAutoHideEnabled, true)
        compare(editor.settings.topBarTrayRevealAnimation, "slide")

        editor.settings.reset()
        compare(editor.settings.topBarTrayAutoHideEnabled, false)
        compare(editor.settings.topBarTrayRevealAnimation, "elastic")
    }

    function test_revealAnimationValidation() {
        compare(Policy.defaultRevealAnimation, "elastic")
        for (const mode of ["elastic", "slide", "fade", "slide-fade", "none"]) {
            verify(Policy.validRevealAnimation(mode))
            compare(Policy.normalizeRevealAnimation(mode), mode)
        }
        for (const invalid of ["", "bounce", "ELASTIC", null, undefined, 42, {}]) {
            verify(!Policy.validRevealAnimation(invalid))
            compare(Policy.normalizeRevealAnimation(invalid), "elastic")
        }
    }

    function test_verifiedCriticalTrayProvidersOnly() {
        // Authoritative Spectacle and KDE Portal identifiers while non-Passive.
        verify(Policy.isVerifiedCriticalTrayItem("spectacle", "spectacle", "Active"))
        verify(Policy.isVerifiedCriticalTrayItem("org.kde.spectacle", "org.kde.spectacle", "NeedsAttention"))
        verify(Policy.isVerifiedCriticalTrayItem("xdp-kde-screencast", "xdp-kde-screencast", "Active"))
        verify(Policy.isVerifiedCriticalTrayItem("ScreenCastPortal", "org.kde.xdg-desktop-portal-kde", "Active"))
        verify(Policy.isVerifiedCriticalTrayItem("RemoteDesktopPortal", "remotedesktopportal", "Active"))

        // Passive status is never critical.
        verify(!Policy.isVerifiedCriticalTrayItem("spectacle", "spectacle", "Passive"))
        verify(!Policy.isVerifiedCriticalTrayItem("xdp-kde-screencast", "xdp-kde-screencast", "Passive"))

        // Unknown / unverified third-party apps (including OBS, Discord, Steam)
        // must never be promoted to critical hold.
        verify(!Policy.isVerifiedCriticalTrayItem("obs", "obs", "Active"))
        verify(!Policy.isVerifiedCriticalTrayItem("com.obsproject.Studio", "com.obsproject.studio", "NeedsAttention"))
        verify(!Policy.isVerifiedCriticalTrayItem("discord", "discord", "NeedsAttention"))
        verify(!Policy.isVerifiedCriticalTrayItem("steam", "steam", "Active"))
        verify(!Policy.isVerifiedCriticalTrayItem("", "", "Active"))
    }

    function test_trayClassificationMatrix() {
        const spectacle = { itemKey: ":1.50/SNI", itemId: "spectacle", title: "Spectacle", status: "Active", needsAttention: false }
        const portal = { itemKey: ":1.60/SNI", itemId: "xdp-kde-screencast", title: "Screen Sharing", status: "Active", needsAttention: false }
        const discord = { itemKey: ":1.70/SNI", itemId: "discord", title: "Discord", status: "Active", needsAttention: false }
        const discordAlert = { itemKey: ":1.70/SNI", itemId: "discord", title: "Discord", status: "NeedsAttention", needsAttention: true }
        const steamPassive = { itemKey: ":1.80/SNI", itemId: "steam", title: "Steam", status: "Passive", needsAttention: false }

        // Feature OFF: ordinary active apps stay fixed on bar; passive/hidden go to overflow.
        compare(Policy.classifyTrayItem({}, discord, false), "fixed")
        compare(Policy.classifyTrayItem({}, steamPassive, false), "overflow")
        compare(Policy.classifyTrayItem({ discord: "hidden" }, discord, false), "overflow")
        compare(Policy.classifyTrayItem({ steam: "shown" }, steamPassive, false), "fixed")

        // Feature ON: automatic active apps move to expandable.
        compare(Policy.classifyTrayItem({}, discord, true), "expandable")
        // Always show stays fixed even when auto-hide is ON.
        compare(Policy.classifyTrayItem({ discord: "shown" }, discord, true), "fixed")
        // Always hidden stays in overflow even when auto-hide is ON.
        compare(Policy.classifyTrayItem({ discord: "hidden" }, discord, true), "overflow")
        // Background apps follow the accordion unless explicitly pinned or hidden.
        compare(Policy.classifyTrayItem({}, steamPassive, true), "expandable")
        compare(Policy.classifyTrayItem({ steam: "hidden" }, steamPassive, true), "overflow")
        compare(Policy.classifyTrayItem({ steam: "shown" }, steamPassive, true), "fixed")

        // Ordinary NeedsAttention promotes eligible auto item to fixed,
        // without overriding Always hidden.
        compare(Policy.classifyTrayItem({}, discordAlert, true), "fixed")
        compare(Policy.classifyTrayItem({ discord: "hidden" }, discordAlert, true), "overflow")
        verify(Policy.isTrayItemInOverflow({ discord: "hidden" }, discordAlert, true))

        // Verified critical overrides Always hidden AND automatic grouping,
        // and removes duplicate from overflow.
        compare(Policy.classifyTrayItem({ spectacle: "hidden" }, spectacle, true), "fixed")
        verify(!Policy.isTrayItemInOverflow({ spectacle: "hidden" }, spectacle, true))
        compare(Policy.classifyTrayItem({ "xdp-kde-screencast": "hidden" }, portal, false), "fixed")
        verify(!Policy.isTrayItemInOverflow({ "xdp-kde-screencast": "hidden" }, portal, false))
    }

    function test_panelIndicatorClassificationMatrix() {
        const controls = {
            camera: { available: true, inUse: true },
            printers: { available: true, hasError: true }
        }
        const idleControls = {
            camera: { available: true, inUse: false },
            printers: { available: true, hasError: false }
        }

        verify(Policy.isVerifiedCriticalIndicator("camera", controls))
        verify(Policy.isVerifiedCriticalIndicator("printers", controls))
        verify(!Policy.isVerifiedCriticalIndicator("camera", idleControls))
        verify(!Policy.isVerifiedCriticalIndicator("printers", idleControls))
        verify(!Policy.isVerifiedCriticalIndicator("wifi", controls))

        // DND stays Control Centre only.
        compare(Policy.classifyPanelIndicator({}, true, "dnd", true, true, false, true), "hidden")
        // Energy stays fixed when available.
        compare(Policy.classifyPanelIndicator({}, false, "energy", true, true, false, true), "fixed")
        compare(Policy.classifyPanelIndicator({}, false, "energy", false, false, false, true), "hidden")
        // panelShowAll keeps system indicators fixed even when autoHideEnabled is true.
        compare(Policy.classifyPanelIndicator({}, true, "wifi", true, true, false, true), "fixed")
        // Automatic relevant indicator becomes expandable when autoHideEnabled is true.
        compare(Policy.classifyPanelIndicator({}, false, "wifi", true, true, false, true), "expandable")
        compare(Policy.classifyPanelIndicator({}, false, "wifi", true, true, false, false), "fixed")
        // Always show stays fixed; Always hidden stays hidden unless critical.
        compare(Policy.classifyPanelIndicator({ wifi: "shown" }, false, "wifi", true, true, false, true), "fixed")
        compare(Policy.classifyPanelIndicator({ wifi: "hidden" }, false, "wifi", true, true, false, true), "hidden")
        // Verified critical overrides Always hidden and automatic grouping.
        compare(Policy.classifyPanelIndicator({ camera: "hidden" }, false, "camera", true, true, true, true), "fixed")
        compare(Policy.classifyPanelIndicator({ printers: "hidden" }, false, "printers", true, true, true, true), "fixed")
    }

    function test_partitionAndMultipleCriticalReasons() {
        const controls = {
            camera: { available: true, inUse: true },
            printers: { available: true, hasError: false }
        }
        const entries = [
            { id: "wifi", available: true, relevant: true },
            { id: "bluetooth", available: true, relevant: true },
            { id: "energy", available: true, relevant: true },
            { id: "camera", available: true, relevant: true },
            { id: "printers", available: true, relevant: false }
        ]
        const result = Policy.partitionPanelEntries(
            entries,
            { wifi: "shown", camera: "hidden" },
            false,
            controls,
            true)

        compare(result.fixed.map(e => e.id), ["wifi", "energy", "camera"])
        compare(result.expandable.map(e => e.id), ["bluetooth"])
        compare(result.criticalIds, ["camera"])

        // Multiple simultaneous critical reasons (two recordings + camera).
        const trayItems = [
            { itemKey: ":1.10/SNI", itemId: "spectacle", title: "Spectacle", status: "Active" },
            { itemKey: ":1.20/SNI", itemId: "xdp-kde-screencast", title: "Portal", status: "Active" },
            { itemKey: ":1.30/SNI", itemId: "discord", title: "Discord", status: "NeedsAttention", needsAttention: true }
        ]
        const reasons = Policy.collectCriticalReasons(trayItems, controls)
        compare(reasons, ["tray::1.10/SNI", "tray::1.20/SNI", "indicator:camera"])

        // Clearing one recording still leaves the second recording and camera active.
        const remaining = Policy.collectCriticalReasons([trayItems[1], trayItems[2]], controls)
        compare(remaining, ["tray::1.20/SNI", "indicator:camera"])

        // Clearing all verified critical reasons empties the list even if ordinary attention remains.
        const none = Policy.collectCriticalReasons([trayItems[2]], { camera: { available: true, inUse: false } })
        compare(none.length, 0)
    }
}
