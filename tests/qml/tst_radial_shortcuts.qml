// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtTest
import org.kde.kirigami as Kirigami
import "../../modules/settings"

// The provider delivers Qt sequences (QVariantList of QVariantMap entries with
// QStringList bindings). QML list properties reproduce those sequence types:
// Array.isArray() is false, unlike the JavaScript-array test stub.
TestCase {
    id: test
    name: "RadialShortcuts"
    when: windowShown
    width: 820
    height: 800
    property int configureRequests: 0

    Window {
        id: host
        width: 820
        height: 800
        color: Kirigami.Theme.backgroundColor
        PunchiRadialShortcutsSection {
            id: section
            x: 8
            y: 8
            width: host.width - 16
            shortcutHints: nativeProvider
            onConfigureRequested: test.configureRequests += 1
        }
    }

    QtObject {
        id: nativeStrings
        property list<string> forward: ["Alt+Tab", "Meta+Tab"]
        property list<string> reverse: ["Alt+Shift+Tab"]
        property list<string> appForward: ["Alt+`"]
        property list<string> altForward: ["Meta+Tab"]
        property list<string> altReverse: ["Meta+Shift+Tab"]
        property list<string> altAppReverse: ["Meta+`"]
        property list<string> empty: []
        property list<string> updatedForward: ["Alt+F1", "Meta+F1"]
        property list<var> badStrings: ["Alt+Tab", null, ""]
    }

    QtObject {
        id: nativeData
        property list<var> main: []
        property list<var> alt: []
    }

    QtObject {
        id: nativeProvider
        property bool providerAvailable: true
        property bool active: false
        property int refreshCalls: 0
        property list<var> windowSwitcherMainShortcuts: []
        property list<var> windowSwitcherAlternativeShortcuts: []
        function refresh(): void { refreshCalls += 1 }
        onActiveChanged: if (active) refresh()
    }

    QtObject {
        id: jsProvider
        property bool providerAvailable: true
        property bool active: false
        property var windowSwitcherMainShortcuts: []
        property var windowSwitcherAlternativeShortcuts: []
        function refresh(): void {}
    }

    QtObject {
        id: replacementProvider
        property bool providerAvailable: true
        property bool active: false
        property list<var> windowSwitcherMainShortcuts: []
        property list<var> windowSwitcherAlternativeShortcuts: []
        function refresh(): void {}
    }

    QtObject {
        id: replacementAltData
        property list<var> list: []
    }

    QtObject {
        id: malformedProvider
        property bool providerAvailable: true
        property var windowSwitcherMainShortcuts: "Alt+Tab"
        property var windowSwitcherAlternativeShortcuts: null
        function refresh(): void {}
    }

    function installNativeFullData(): void {
        const s = nativeStrings
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: s.forward },
            { id: "reverse", available: true, assigned: true, bindings: s.reverse },
            { id: "currentAppForward", available: true, assigned: true, bindings: s.appForward },
            { id: "currentAppReverse", available: true, assigned: false, bindings: s.empty }
        ]
        nativeData.alt = [
            { id: "altForward", available: true, assigned: true, bindings: s.altForward },
            { id: "altReverse", available: true, assigned: true, bindings: s.altReverse },
            { id: "altCurrentAppForward", available: true, assigned: false, bindings: s.empty },
            { id: "altCurrentAppReverse", available: true, assigned: true, bindings: s.altAppReverse }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        nativeProvider.windowSwitcherAlternativeShortcuts = nativeData.alt
    }

    function installJsFullData(): void {
        jsProvider.windowSwitcherMainShortcuts = [
            { id: "forward", available: true, assigned: true, bindings: ["Alt+Tab", "Meta+Tab"] },
            { id: "reverse", available: true, assigned: true, bindings: ["Alt+Shift+Tab"] },
            { id: "currentAppForward", available: true, assigned: true, bindings: ["Alt+`"] },
            { id: "currentAppReverse", available: true, assigned: false, bindings: [] }
        ]
        jsProvider.windowSwitcherAlternativeShortcuts = [
            { id: "altForward", available: true, assigned: true, bindings: ["Meta+Tab"] },
            { id: "altReverse", available: true, assigned: true, bindings: ["Meta+Shift+Tab"] },
            { id: "altCurrentAppForward", available: true, assigned: false, bindings: [] },
            { id: "altCurrentAppReverse", available: true, assigned: true, bindings: ["Meta+`"] }
        ]
    }

    function rowFor(id: string, alternative: bool): var {
        const name = (alternative ? "radialAltShortcut-" : "radialMainShortcut-") + id
        const row = findChild(section, name)
        verify(row !== null, name)
        return row
    }

    function bindingTexts(row: var): var {
        const texts = []
        for (let index = 0; index < 16; ++index) {
            const cap = findChild(row, row.objectName + "-binding-" + index)
            if (!cap)
                break
            texts.push(String(cap.text))
        }
        return texts
    }

    function statusText(row: var): string {
        const status = findChild(row, row.objectName + "-status")
        verify(status !== null, row.objectName + "-status")
        return status.visible ? String(status.text) : ""
    }

    function renderedRow(id: string, alternative: bool): var {
        const row = rowFor(id, alternative)
        return {
            bindings: bindingTexts(row),
            status: statusText(row),
            accessible: String(row.Accessible.name)
        }
    }

    function init(): void {
        configureRequests = 0
        host.width = 820
        host.height = 900
        section.shortcutHints = nativeProvider
        section.configureAvailable = true
        section.shortcutsExpanded = false
        section.alternativesExpanded = false
        section.behaviorExpanded = false
        nativeProvider.providerAvailable = true
        nativeProvider.active = false
        nativeProvider.refreshCalls = 0
        installNativeFullData()
        host.show()
        tryCompare(host, "visible", true)
    }

    function cleanup(): void {
        host.hide()
    }

    function test_nativeSequencesRenderAllEightActions(): void {
        verify(!Array.isArray(nativeProvider.windowSwitcherMainShortcuts),
            "the fixture must behave like a C++ QVariantList")
        verify(!Array.isArray(nativeProvider.windowSwitcherMainShortcuts[0].bindings),
            "the fixture bindings must behave like a C++ QStringList")
        section.shortcutsExpanded = true
        section.alternativesExpanded = true
        compare(bindingTexts(rowFor("forward", false)), ["Alt+Tab", "Meta+Tab"])
        compare(bindingTexts(rowFor("reverse", false)), ["Alt+Shift+Tab"])
        compare(bindingTexts(rowFor("currentAppForward", false)), ["Alt+`"])
        compare(bindingTexts(rowFor("currentAppReverse", false)), [])
        compare(bindingTexts(rowFor("altForward", true)), ["Meta+Tab"])
        compare(bindingTexts(rowFor("altReverse", true)), ["Meta+Shift+Tab"])
        compare(bindingTexts(rowFor("altCurrentAppForward", true)), [])
        compare(bindingTexts(rowFor("altCurrentAppReverse", true)), ["Meta+`"])
        compare(statusText(rowFor("forward", false)), "")
        compare(statusText(rowFor("currentAppReverse", false)), "Not assigned")
        compare(statusText(rowFor("altCurrentAppForward", true)), "Not assigned")
        compare(rowFor("forward", false).Accessible.name, "Next window: Alt+Tab or Meta+Tab")
        compare(rowFor("currentAppReverse", false).Accessible.name,
            "Previous window of current app: Not assigned")
        compare(rowFor("forward", false).Accessible.role, Accessible.StaticText)
        compare(rowFor("forward", false).activeFocusOnTab, false)
        compare(findChild(rowFor("forward", false), "radialMainShortcut-forward-binding-0").Accessible.ignored, true)
        const capsule = findChild(rowFor("forward", false), "radialMainShortcut-forward-capsule-0")
        verify(capsule !== null)
        compare(capsule.Accessible.ignored, true)
        compare(capsule.activeFocusOnTab, false)
    }

    function test_jsArraysAgreeWithNativeSequencesForAllEightRows(): void {
        installJsFullData()
        compare(Array.isArray(jsProvider.windowSwitcherMainShortcuts), true)
        section.shortcutsExpanded = true
        section.alternativesExpanded = true
        tryVerify(function() { return statusText(rowFor("altCurrentAppForward", true)) === "Not assigned" })
        const ids = ["forward", "reverse", "currentAppForward", "currentAppReverse"]
        const nativeMain = ids.map(id => renderedRow(id, false))
        const nativeAlt = [
            "altForward", "altReverse", "altCurrentAppForward", "altCurrentAppReverse"
        ].map(id => renderedRow(id, true))
        section.shortcutHints = jsProvider
        tryVerify(function() { return renderedRow("forward", false).bindings.length === 2 })
        for (let index = 0; index < ids.length; ++index) {
            const actual = renderedRow(ids[index], false)
            compare(actual.bindings, nativeMain[index].bindings, ids[index] + " bindings")
            compare(actual.status, nativeMain[index].status, ids[index] + " status")
            compare(actual.accessible, nativeMain[index].accessible, ids[index] + " accessible")
        }
        const altIds = ["altForward", "altReverse", "altCurrentAppForward", "altCurrentAppReverse"]
        for (let index = 0; index < altIds.length; ++index) {
            const actual = renderedRow(altIds[index], true)
            compare(actual.bindings, nativeAlt[index].bindings, altIds[index] + " bindings")
            compare(actual.status, nativeAlt[index].status, altIds[index] + " status")
            compare(actual.accessible, nativeAlt[index].accessible, altIds[index] + " accessible")
        }
    }

    function test_reorderedAndMissingEntriesMatchById(): void {
        section.shortcutsExpanded = true
        const s = nativeStrings
        nativeData.main = [
            { id: "currentAppForward", available: true, assigned: true, bindings: s.appForward },
            { id: "forward", available: true, assigned: true, bindings: s.forward },
            { id: "reverse", available: true, assigned: true, bindings: s.reverse }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        compare(bindingTexts(rowFor("forward", false)), ["Alt+Tab", "Meta+Tab"])
        compare(bindingTexts(rowFor("reverse", false)), ["Alt+Shift+Tab"])
        compare(bindingTexts(rowFor("currentAppForward", false)), ["Alt+`"])
        compare(statusText(rowFor("currentAppReverse", false)), "Unavailable")
        compare(bindingTexts(rowFor("currentAppReverse", false)), [])
    }

    function test_unavailableAndMalformedDataNeverLookUnassigned(): void {
        section.shortcutsExpanded = true
        section.shortcutHints = null
        for (const id of ["forward", "reverse", "currentAppForward", "currentAppReverse"])
            compare(statusText(rowFor(id, false)), "Unavailable", id)
        compare(bindingTexts(rowFor("forward", false)), [])

        section.shortcutHints = malformedProvider
        tryVerify(function() { return statusText(rowFor("forward", false)) === "Unavailable" })
        for (const id of ["forward", "reverse", "currentAppForward", "currentAppReverse"])
            compare(statusText(rowFor(id, false)), "Unavailable", id)

        section.shortcutHints = nativeProvider
        nativeProvider.providerAvailable = false
        tryVerify(function() { return statusText(rowFor("forward", false)) === "Unavailable" })
        compare(bindingTexts(rowFor("forward", false)), [])
        nativeProvider.providerAvailable = true
        tryVerify(function() { return bindingTexts(rowFor("forward", false)).length === 2 })

        const s = nativeStrings
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: "Alt+Tab" },
            { id: "reverse", available: true, assigned: true, bindings: s.empty },
            { id: "currentAppForward", available: true, assigned: false, bindings: s.appForward },
            { id: "currentAppReverse", available: "yes", assigned: false, bindings: s.empty }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryVerify(function() { return statusText(rowFor("forward", false)) === "Unavailable" })
        for (const id of ["forward", "reverse", "currentAppForward", "currentAppReverse"]) {
            compare(statusText(rowFor(id, false)), "Unavailable", id)
            compare(bindingTexts(rowFor(id, false)), [], id)
        }

        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: s.badStrings },
            { id: "reverse", available: true, assigned: true }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        compare(statusText(rowFor("forward", false)), "Unavailable")
        compare(statusText(rowFor("reverse", false)), "Unavailable")

        nativeData.main = [
            null,
            "Alt+Tab",
            { id: "currentAppForward", available: true, assigned: true, bindings: s.appForward }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryVerify(function() { return bindingTexts(rowFor("currentAppForward", false)).length === 1 })
        compare(bindingTexts(rowFor("currentAppForward", false)), ["Alt+`"])
        compare(statusText(rowFor("forward", false)), "Unavailable")
        compare(statusText(rowFor("reverse", false)), "Unavailable")
    }

    function test_providerLossRecoveryAndShortcutUpdates(): void {
        section.shortcutsExpanded = true
        section.alternativesExpanded = true
        compare(bindingTexts(rowFor("forward", false)), ["Alt+Tab", "Meta+Tab"])
        section.shortcutHints = null
        compare(statusText(rowFor("forward", false)), "Unavailable")
        compare(bindingTexts(rowFor("forward", false)), [])
        section.shortcutHints = nativeProvider
        compare(bindingTexts(rowFor("forward", false)), ["Alt+Tab", "Meta+Tab"])
        compare(statusText(rowFor("forward", false)), "")

        const s = nativeStrings
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: s.updatedForward },
            { id: "reverse", available: true, assigned: true, bindings: s.reverse },
            { id: "currentAppForward", available: true, assigned: false, bindings: s.empty },
            { id: "currentAppReverse", available: true, assigned: true, bindings: s.altAppReverse }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryVerify(function() { return bindingTexts(rowFor("forward", false))[0] === "Alt+F1" })
        compare(bindingTexts(rowFor("forward", false)), ["Alt+F1", "Meta+F1"])
        compare(bindingTexts(rowFor("currentAppForward", false)), [])
        compare(statusText(rowFor("currentAppForward", false)), "Not assigned")
        compare(rowFor("forward", false).Accessible.name, "Next window: Alt+F1 or Meta+F1")

        // Replacing the provider object replaces the readings, including a
        // secondary-binding-only change in the alternative profile.
        replacementProvider.windowSwitcherMainShortcuts = nativeData.main
        replacementProvider.windowSwitcherAlternativeShortcuts = nativeData.alt
        section.shortcutHints = replacementProvider
        tryVerify(function() { return bindingTexts(rowFor("forward", false))[0] === "Alt+F1" })
        const alt = [
            { id: "altForward", available: true, assigned: true, bindings: s.updatedForward },
            { id: "altReverse", available: true, assigned: true, bindings: s.altReverse },
            { id: "altCurrentAppForward", available: true, assigned: false, bindings: s.empty },
            { id: "altCurrentAppReverse", available: true, assigned: true, bindings: s.altAppReverse }
        ]
        replacementAltData.list = alt
        replacementProvider.windowSwitcherAlternativeShortcuts = replacementAltData.list
        compare(bindingTexts(rowFor("altForward", true)), ["Alt+F1", "Meta+F1"])
        compare(bindingTexts(rowFor("altReverse", true)), ["Meta+Shift+Tab"])
    }

    function test_approvedHelpTooltipsAndReadError(): void {
        const forward = rowFor("forward", false)
        const appForward = rowFor("currentAppForward", false)
        const altAppForward = rowFor("altCurrentAppForward", true)
        compare(forward.Accessible.description, "Switch between open windows.")
        compare(appForward.Accessible.description,
            "Switch between windows of the same application.")
        compare(altAppForward.Accessible.description,
            "Switch between windows of the same application.")
        compare(forward.activeFocusOnTab, false)

        const readError = findChild(section, "radialShortcutReadError")
        verify(readError !== null)
        compare(readError.visible, false)
        compare(readError.text, "Could not read the KDE keyboard shortcuts. Try again later.")

        section.shortcutsExpanded = true
        section.alternativesExpanded = true
        tryVerify(function() { return forward.visible && altAppForward.visible
            && forward.height > 0 && altAppForward.height > 0 })
        waitForRendering(host.contentItem)
        const rowTip = findChild(forward, "radialMainShortcut-forward-tooltip")
        verify(rowTip !== null)
        compare(rowTip.text, "Switch between open windows.")
        rowTip.delay = 0
        mouseMove(forward, 8, 8)
        tryCompare(forward, "hovered", true)
        tryCompare(rowTip, "visible", true)
        mouseMove(host.contentItem, 1, 1)
        tryCompare(rowTip, "visible", false)

        const toggle = findChild(section, "windowsRadialAdvancedToggle")
        const advancedTip = findChild(section, "windowsRadialAdvancedTooltip")
        verify(advancedTip !== null)
        compare(toggle.Accessible.description,
            "KDE lets you configure a second window switcher with its own shortcuts.")
        toggle.forceActiveFocus(Qt.TabFocusReason)
        advancedTip.delay = 0
        tryCompare(advancedTip, "visible", true)
        compare(advancedTip.text,
            "KDE lets you configure a second window switcher with its own shortcuts.")

        section.shortcutHints = null
        tryVerify(function() { return readError.visible })
        section.shortcutHints = nativeProvider
        tryVerify(function() { return !readError.visible })
        nativeProvider.providerAvailable = false
        tryVerify(function() { return readError.visible })
        nativeProvider.providerAvailable = true
        tryVerify(function() { return !readError.visible })
    }

    function test_configureActionAndKeyboardDisclosure(): void {
        const button = findChild(section, "openKdeTaskSwitcher")
        verify(button !== null)
        compare(button.visible, true)
        compare(button.enabled, true)
        compare(button.text, "Configure in KDE")
        const shortcutsToggle = findChild(section, "windowsRadialShortcutsToggle")
        const alternativesToggle = findChild(section, "windowsRadialAdvancedToggle")
        const behaviorToggle = findChild(section, "windowsRadialBehaviorToggle")
        const shortcutsContent = findChild(section, "windowsRadialShortcutsContent")
        const advanced = findChild(section, "windowsRadialAdvancedSection")
        const behavior = findChild(section, "windowsRadialBehaviorSection")
        verify(shortcutsToggle !== null && alternativesToggle !== null && behaviorToggle !== null)
        verify(shortcutsContent !== null && advanced !== null && behavior !== null)

        // The gear is isolated from the disclosure and keeps the exact launch path.
        button.clicked()
        compare(configureRequests, 1)
        compare(section.shortcutsExpanded, false)
        compare(shortcutsToggle.checked, false)
        compare(shortcutsContent.visible, false)
        compare(advanced.visible, false)
        compare(behavior.visible, false)
        section.configureAvailable = false
        compare(button.enabled, false)

        shortcutsToggle.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(shortcutsToggle, "activeFocus", true)
        keyClick(Qt.Key_Space)
        tryVerify(function() { return section.shortcutsExpanded })
        compare(shortcutsToggle.checked, true)
        compare(shortcutsContent.visible, true)
        compare(bindingTexts(rowFor("forward", false)), ["Alt+Tab", "Meta+Tab"])

        alternativesToggle.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(alternativesToggle, "activeFocus", true)
        keyClick(Qt.Key_Space)
        tryVerify(function() { return section.alternativesExpanded })
        compare(advanced.visible, true)

        behaviorToggle.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(behaviorToggle, "activeFocus", true)
        keyClick(Qt.Key_Return)
        tryVerify(function() { return section.behaviorExpanded })
        compare(behavior.visible, true)
        compare(section.shortcutsExpanded, true)
        compare(section.alternativesExpanded, true)

        // Folding the parent keeps the nested selection and returns focus to it
        // when a descendant currently owns focus.
        alternativesToggle.forceActiveFocus(Qt.TabFocusReason)
        tryCompare(alternativesToggle, "activeFocus", true)
        shortcutsToggle.checked = false
        shortcutsToggle.toggled()
        tryVerify(function() { return !section.shortcutsExpanded })
        verify(section.alternativesExpanded)
        verify(section.behaviorExpanded)
        compare(shortcutsContent.visible, false)
        compare(shortcutsToggle.activeFocus, true)

        shortcutsToggle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        tryVerify(function() { return section.shortcutsExpanded })
        verify(section.alternativesExpanded)
        compare(advanced.visible, true)

        const before = section.shortcutsExpanded
        button.clicked()
        compare(section.shortcutsExpanded, before)
        compare(configureRequests, 2)
        compare(nativeProvider.refreshCalls, 0)
    }

    function test_collapsedSummaryHelperAndCapsules(): void {
        const summary = findChild(section, "radialShortcutsSummary")
        const helper = findChild(section, "radialShortcutHelper")
        const shortcutsToggle = findChild(section, "windowsRadialShortcutsToggle")
        verify(summary !== null && helper !== null && shortcutsToggle !== null)
        verify(summary.visible)
        compare(summary.text, "Alt+Tab")
        verify(summary.text !== "Meta+Tab")
        compare(helper.visible, false)
        compare(shortcutsToggle.Accessible.description, "Next window: Alt+Tab")

        section.shortcutsExpanded = true
        tryVerify(function() { return findChild(section, "windowsRadialShortcutsContent").visible })
        compare(summary.visible, false)
        verify(helper.visible)
        compare(helper.text, "You can use any of the combinations in each row.")

        const row = rowFor("forward", false)
        const capsule = findChild(row, "radialMainShortcut-forward-capsule-0")
        verify(capsule !== null)
        compare(capsule.Accessible.ignored, true)
        compare(capsule.activeFocusOnTab, false)
        compare(findChild(row, "radialMainShortcut-forward-binding-0").text, "Alt+Tab")
        const or1 = findChild(row, "radialMainShortcut-forward-or-1")
        verify(or1 !== null)
        compare(or1.text, "or")

        // The summary follows the provider's current forward binding, never a hard-coded Alt+Tab.
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: nativeStrings.reverse },
            { id: "reverse", available: true, assigned: true, bindings: nativeStrings.reverse },
            { id: "currentAppForward", available: true, assigned: true, bindings: nativeStrings.appForward },
            { id: "currentAppReverse", available: true, assigned: false, bindings: nativeStrings.empty }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryCompare(summary, "text", "Alt+Shift+Tab")
        compare(shortcutsToggle.Accessible.description, "Next window: Alt+Shift+Tab")

        // With only single or unassigned visible rows the helper is not shown.
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: nativeStrings.reverse },
            { id: "reverse", available: false, assigned: false, bindings: nativeStrings.empty }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryVerify(function() { return !helper.visible })
        compare(shortcutsToggle.Accessible.description, "Next window: Alt+Shift+Tab")

        section.shortcutsExpanded = false
        tryVerify(function() { return summary.visible && shortcutsToggle.Accessible.description === "Next window: Alt+Shift+Tab" })

        // Unassigned and unavailable forward states stay explicit in the summary.
        nativeData.main = [
            { id: "forward", available: true, assigned: false, bindings: nativeStrings.empty }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        tryVerify(function() {
            return !summary.visible && shortcutsToggle.Accessible.description === "Not assigned"
        })
        nativeProvider.providerAvailable = false
        tryVerify(function() { return shortcutsToggle.Accessible.description === "Unavailable" })
        compare(summary.visible, false)
    }

    function test_behaviorDisclosureShowsLabelValuePairs(): void {
        const sectionNode = findChild(section, "windowsRadialBehaviorToggle")
        const behavior = findChild(section, "windowsRadialBehaviorSection")
        verify(sectionNode !== null && behavior !== null)
        compare(behavior.visible, false)
        section.behaviorExpanded = true
        tryVerify(function() { return behavior.visible })
        section.tabBoxBehavior = {
            switchingMode: 0, desktopMode: 1, activitiesMode: 1,
            multiScreenMode: 0, minimizedMode: 0, applicationsMode: 0,
            highlightWindows: true, showTabBox: true, delayTime: 90
        }
        tryVerify(function() {
            const row = findChild(section, "windowsRadialBehavior-order")
            return row !== null && row.Accessible.name === "Order: Recently used"
        })
        const device = findChild(section, "windowsRadialBehavior-display")
        verify(device !== null)
        compare(device.Accessible.name, "Display: On")
        const delay = findChild(section, "windowsRadialBehavior-delay")
        compare(delay.Accessible.name, "Delay: 90 ms")
        section.tabBoxBehavior = {
            switchingMode: 1, desktopMode: 0, activitiesMode: 0,
            multiScreenMode: 1, minimizedMode: 1, applicationsMode: 1,
            highlightWindows: false, showTabBox: false, delayTime: 250
        }
        tryVerify(function() {
            return findChild(section, "windowsRadialBehavior-order").Accessible.name === "Order: Stacking order"
        })
        compare(findChild(section, "windowsRadialBehavior-minimized").Accessible.name,
            "Minimized windows: Excluded")
        compare(findChild(section, "windowsRadialBehavior-highlight").Accessible.name,
            "Highlight: Off")
        compare(findChild(section, "windowsRadialBehavior-delay").Accessible.name,
            "Delay: 250 ms")
    }

    function test_narrowRowsWrapGroupsBeneathLabel(): void {
        section.shortcutsExpanded = true
        const s = nativeStrings
        nativeData.main = [
            { id: "forward", available: true, assigned: true, bindings: s.forward },
            { id: "reverse", available: true, assigned: true, bindings: s.reverse },
            { id: "currentAppForward", available: true, assigned: true, bindings: s.appForward },
            { id: "currentAppReverse", available: false, assigned: false, bindings: s.empty }
        ]
        nativeProvider.windowSwitcherMainShortcuts = nativeData.main
        host.width = 434
        tryVerify(function() { return section.width === 418 })
        const row = rowFor("forward", false)
        tryVerify(function() { return row.compact && findChild(row, "radialMainShortcut-forward-label").height > 0 })
        const label = findChild(row, row.objectName + "-label")
        const flow = findChild(row, row.objectName + "-bindings")
        verify(flow.y >= label.y + label.height - 1,
            "flow y=" + flow.y + " label bottom=" + (label.y + label.height))
        verify(flow.width <= row.width + 1, "flow width=" + flow.width + " row=" + row.width)
        for (let index = 0; index < 2; ++index) {
            const cap = findChild(row, row.objectName + "-binding-" + index)
            verify(cap.x + cap.width <= flow.width + 1,
                "cap " + index + " width=" + cap.width + " x=" + cap.x + " flow=" + flow.width)
        }
        host.width = 566
        tryVerify(function() { return section.width === 550 && !rowFor("forward", false).compact })
        const middleRow = rowFor("forward", false)
        const middleBindings = findChild(middleRow, middleRow.objectName + "-bindings")
        verify(middleBindings.x + middleBindings.width <= middleRow.width + 1)
        host.width = 782
        tryVerify(function() { return section.width === 766 && !rowFor("forward", false).compact })
        const wideRow = rowFor("forward", false)
        const wideLabel = findChild(wideRow, wideRow.objectName + "-label")
        const wideFlow = findChild(wideRow, wideRow.objectName + "-bindings")
        verify(wideLabel.x + wideLabel.width <= wideFlow.x + 1,
            "wide label right=" + (wideLabel.x + wideLabel.width) + " flow x=" + wideFlow.x)
    }
}
