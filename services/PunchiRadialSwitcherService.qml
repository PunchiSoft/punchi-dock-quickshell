// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQml
import "../config"

// Coordinates the staged enable/disable transaction for Punchi Radial and syncs
// validated visual preferences to the standalone INI projection. Never changes
// KWin's TabBox selection on startup, profile import, or default reset.
QtObject {
    id: root
    property var controller: null
    property PunchiShellSettings settings: null

    readonly property bool available: root.controller !== null && root.controller.available === true
    readonly property bool packageInstalled: root.controller !== null && root.controller.packageInstalled === true
    readonly property bool active: root.controller !== null && root.controller.active === true
    readonly property bool ownedByPunchi: root.controller !== null && root.controller.ownedByPunchi === true
    readonly property bool previousStyleRecoverable: root.controller !== null && root.controller.previousStyleRecoverable === true
    readonly property bool immutable: root.controller !== null && root.controller.immutable === true
    readonly property string effectiveStyle: root.controller !== null ? String(root.controller.effectiveStyle || "") : ""
    readonly property string effectiveStyleName: root.controller !== null ? String(root.controller.effectiveStyleName || "") : ""
    readonly property string effectiveStyleProvenance: root.controller !== null ? String(root.controller.effectiveStyleProvenance || "unknown") : "unknown"
    readonly property bool effectiveStyleVerified: root.controller !== null && root.controller.effectiveStyleVerified === true
    readonly property string alternativeStyle: root.controller !== null ? String(root.controller.alternativeStyle || "") : ""
    readonly property bool alternativeUsesRadial: root.controller !== null && root.controller.alternativeUsesRadial === true
    readonly property bool visualizationEnabled: root.controller === null || root.controller.visualizationEnabled !== false
    readonly property var tabBoxBehavior: root.controller !== null && root.controller.tabBoxBehavior ? root.controller.tabBoxBehavior : ({})
    readonly property string lastNoticeCode: root.controller !== null ? String(root.controller.lastNoticeCode || "") : ""
    readonly property string lastError: root.controller !== null ? String(root.controller.lastError || "") : ""

    property bool editing: false
    property bool draftEnabled: false
    property string baselineEffectiveStyle: ""
    readonly property bool dirty: root.editing && root.controller !== null && root.draftEnabled !== root.active

    function refresh(): void {
        if (root.controller !== null && typeof root.controller.refresh === "function")
            root.controller.refresh()
    }

    function begin(): void {
        if (root.controller !== null) {
            if (typeof root.controller.refresh === "function")
                root.controller.refresh()
            if (typeof root.controller.clearFeedback === "function")
                root.controller.clearFeedback()
        }
        root.editing = true
        root.draftEnabled = root.active
        root.baselineEffectiveStyle = root.effectiveStyle
    }

    function cancel(): void {
        root.editing = false
        root.draftEnabled = root.active
        root.baselineEffectiveStyle = root.effectiveStyle
        if (root.controller !== null && typeof root.controller.clearFeedback === "function")
            root.controller.clearFeedback()
    }

    function syncVisualPreferences(): bool {
        if (root.controller === null || root.settings === null
            || typeof root.controller.writeVisualPreferences !== "function") {
            return false
        }
        return root.controller.writeVisualPreferences({
            size: String(root.settings.radialSwitcherSize || "normal"),
            capacity: Number(root.settings.radialSwitcherCapacity || 8),
            hoverAnimation: String(root.settings.radialSwitcherHoverAnimation || "radialHop"),
            showApplicationName: Boolean(root.settings.radialSwitcherShowAppName),
            showWindowTitle: Boolean(root.settings.radialSwitcherShowTitle),
            showPageDots: Boolean(root.settings.radialSwitcherShowDots),
            animatePageTransitions: Boolean(root.settings.radialSwitcherAnimatePage),
            animateCenterTransitions: Boolean(root.settings.radialSwitcherAnimateCenter),
            ringMode: String(root.settings.radialSwitcherRingMode || "fixed")
        })
    }

    function apply(): bool {
        if (!root.editing || root.controller === null)
            return true
        if (root.draftEnabled !== root.active) {
            const ok = root.controller.setEnabled(root.draftEnabled, root.baselineEffectiveStyle)
            root.baselineEffectiveStyle = root.effectiveStyle
            root.draftEnabled = root.active
            if (!ok)
                return false
        }
        root.syncVisualPreferences()
        root.baselineEffectiveStyle = root.effectiveStyle
        root.draftEnabled = root.active
        return true
    }

    function restoreKdeDefault(): bool {
        if (root.controller === null || typeof root.controller.restoreKdeDefault !== "function")
            return false
        const ok = root.controller.restoreKdeDefault()
        root.baselineEffectiveStyle = root.effectiveStyle
        root.draftEnabled = root.active
        return ok
    }

    readonly property Connections controllerChanges: Connections {
        target: root.controller
        function onStateChanged(): void {
            if (!root.editing || !root.dirty) {
                root.draftEnabled = root.active
                root.baselineEffectiveStyle = root.effectiveStyle
            }
        }
    }

    readonly property Connections settingsChanges: Connections {
        target: root.settings
        function onRadialSwitcherSizeChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherCapacityChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherHoverAnimationChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherShowAppNameChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherShowTitleChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherShowDotsChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherAnimatePageChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherAnimateCenterChanged(): void { root.syncVisualPreferences() }
        function onRadialSwitcherRingModeChanged(): void { root.syncVisualPreferences() }
        function onProfileApplied(): void { root.syncVisualPreferences() }
    }
}
