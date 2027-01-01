// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "../config"

QtObject {
    id: root
    required property PunchiShellSettings settings
    readonly property PunchiShellSettings draft: PunchiShellSettings {}
    property bool active: false
    property bool committing: false
    property var baseline: null
    readonly property bool dirty: active && baseline !== null
        && JSON.stringify(draft.snapshot()) !== JSON.stringify(baseline)

    function copy(data: var): var { return JSON.parse(JSON.stringify(data)) }
    // Publish the pending size and magnification so the dock can render them
    // before Apply. These are transient values: snapshot() never reads them and
    // every other setting still waits for Apply.
    function publishAppearancePreview(): void {
        if (!active) {
            settings.appearancePreviewActive = false
            return
        }
        settings.previewSizePercent = draft.sizePercent
        settings.previewMaximumIconScale = draft.maximumIconScale
        settings.previewMagnificationEnabled = draft.magnificationEnabled
        settings.previewEdgeMargin = draft.edgeMargin
        settings.appearancePreviewActive = true
    }
    function clearAppearancePreview(): void {
        settings.appearancePreviewActive = false
        settings.previewEdgeMargin = -1
    }
    function begin(): void {
        baseline = copy(settings.snapshot())
        draft.restore(baseline)
        active = true
        publishAppearancePreview()
    }
    function cancel(): void {
        active = false
        clearAppearancePreview()
        baseline = copy(settings.snapshot())
        draft.restore(baseline)
    }
    function synchronize(): void {
        if (!active || committing || settings.bulkChange) return
        const current = settings.snapshot()
        const edited = copy(draft.snapshot())
        const nextBaseline = copy(baseline)
        for (const key of Object.keys(current)) {
            // Follow external changes only where this editor has no conflicting edit.
            if (JSON.stringify(edited[key]) === JSON.stringify(baseline[key])
                || JSON.stringify(edited[key]) === JSON.stringify(current[key])) {
                edited[key] = current[key]
                nextBaseline[key] = current[key]
            }
        }
        draft.restore(edited)
        baseline = nextBaseline
        publishAppearancePreview()
    }
    function apply(): void {
        if (!active) return
        const merged = copy(settings.snapshot())
        const edited = draft.snapshot()
        for (const key of Object.keys(merged))
            if (JSON.stringify(edited[key]) !== JSON.stringify(baseline[key]))
                merged[key] = edited[key]
        committing = true
        settings.restore(merged)
        committing = false
        begin()
    }
    readonly property Connections changes: Connections {
        target: root.settings
        function onLanguageModeChanged() { root.synchronize() }
        function onDownloadsViewChanged() { root.synchronize() }
        function onContainersChanged() { root.synchronize() }
        function onDockEdgeChanged() { root.synchronize() }
        function onEdgeMarginChanged() { root.synchronize() }
        function onPanelModeChanged() { root.synchronize() }
        function onScreenModeChanged() { root.synchronize() }
        function onSelectedScreensChanged() { root.synchronize() }
        function onDesktopModeChanged() { root.synchronize() }
        function onSelectedDesktopsChanged() { root.synchronize() }
        function onActivityModeChanged() { root.synchronize() }
        function onSelectedActivitiesChanged() { root.synchronize() }
        function onRunningMarkersFollowDesktopChanged() { root.synchronize() }
        function onAvoidInnerEdgeAutoHideChanged() { root.synchronize() }
        function onTopBarEnabledChanged() { root.synchronize() }
        function onNotificationFallbackEnabledChanged() { root.synchronize() }
        function onNotificationFallbackHistoryEnabledChanged() { root.synchronize() }
        function onTopBarVisibilityChanged() { root.synchronize() }
        function onTopBarOverMenuChanged() { root.synchronize() }
        function onTopBarScreenModeChanged() { root.synchronize() }
        function onTopBarSelectedScreensChanged() { root.synchronize() }
        function onTopBarDesktopModeChanged() { root.synchronize() }
        function onTopBarSelectedDesktopsChanged() { root.synchronize() }
        function onTopBarActivityModeChanged() { root.synchronize() }
        function onTopBarSelectedActivitiesChanged() { root.synchronize() }
        function onTopBarOpacityChanged() { root.synchronize() }
        function onTopBarFloatingChanged() { root.synchronize() }
        function onTopBarFloatingAttachOnContactChanged() { root.synchronize() }
        function onTopBarHeightChanged() { root.synchronize() }
        function onTopBarIconSizeChanged() { root.synchronize() }
        function onTopBarClockTimeFormatChanged() { root.synchronize() }
        function onTopBarClockDateFormatChanged() { root.synchronize() }
        function onTopBarClockAlignmentChanged() { root.synchronize() }
        function onTopBarClockPopupModeChanged() { root.synchronize() }
        function onTopBarClockShowCpuPillChanged() { root.synchronize() }
        function onTopBarClockShowMediaPillChanged() { root.synchronize() }
        function onTopBarClockMediaSpectrumEnabledChanged() { root.synchronize() }
        function onTopBarClockMediaSpectrumMulticolorChanged() { root.synchronize() }
        function onTopBarClockMediaArtworkStyleChanged() { root.synchronize() }
        function onTopBarClockMediaLayoutChanged() { root.synchronize() }
        function onTopBarClockMediaEqualizerEnabledChanged() { root.synchronize() }
        function onTopBarPerformanceAlertsChanged() { root.synchronize() }
        function onTopBarMediaEqProfilesChanged() { root.synchronize() }
        function onTopBarMediaEqColorModeChanged() { root.synchronize() }
        function onTopBarMediaEqCustomColorChanged() { root.synchronize() }
        function onAudioPrecautionsShownChanged() { root.synchronize() }
        function onAudioWarningsEnabledChanged() { root.synchronize() }
        function onTopBarClockShowWeatherPillChanged() { root.synchronize() }
        function onTopBarWeatherUnitChanged() { root.synchronize() }
        function onTopBarWeatherLocationChanged() { root.synchronize() }
        function onTopBarPowerProfileColorEnabledChanged() { root.synchronize() }
        function onTopBarPowerSaverColorChanged() { root.synchronize() }
        function onTopBarBalancedColorChanged() { root.synchronize() }
        function onTopBarPerformanceColorChanged() { root.synchronize() }
        function onTopBarThirdPartyTrayEnabledChanged() { root.synchronize() }
        function onTopBarTrayAutoHideEnabledChanged() { root.synchronize() }
        function onTopBarTrayRevealAnimationChanged() { root.synchronize() }
        function onTopBarTrayItemModesChanged() { root.synchronize() }
        function onTopBarShowBatteryPercentageChanged() { root.synchronize() }
        function onTopBarBrightnessOsdVisibleChanged() { root.synchronize() }
        function onTopBarCalendarHolidaysEnabledChanged() { root.synchronize() }
        function onTopBarCalendarHolidayRegionChanged() { root.synchronize() }
        function onTopBarMenuButtonIconChanged() { root.synchronize() }
        function onTopBarMenuButtonShowTextChanged() { root.synchronize() }
        function onTopBarMenuButtonTextChanged() { root.synchronize() }
        function onControlCenterKeepOpenChanged() { root.synchronize() }
        function onControlCenterPinnedAppsChanged() { root.synchronize() }
        function onPanelItemModesChanged() { root.synchronize() }
        function onPanelShowAllChanged() { root.synchronize() }
        function onControlCenterLayoutChanged() { root.synchronize() }
        function onControlCenterItemModesChanged() { root.synchronize() }
        function onControlCenterShowAllChanged() { root.synchronize() }
        function onControlCenterModeChanged() { root.synchronize() }
        function onControlCenterCustomChanged() { root.synchronize() }
        function onControlCenterScaleChanged() { root.synchronize() }
        function onSizePercentChanged() { root.synchronize() }
        function onMagnificationEnabledChanged() { root.synchronize() }
        function onWindowPreviewGeometryChanged() { root.synchronize() }
        function onWindowPreviewShowArrowsChanged() { root.synchronize() }
        function onReducedMotionChanged() { root.synchronize() }
        function onBounceEnabledChanged() { root.synchronize() }
        function onWindowMinimizeReactionChanged() { root.synchronize() }
        function onMinimizeEffectChanged() { root.synchronize() }
        function onRadialSwitcherSizeChanged() { root.synchronize() }
        function onRadialSwitcherCapacityChanged() { root.synchronize() }
        function onRadialSwitcherHoverAnimationChanged() { root.synchronize() }
        function onRadialSwitcherShowAppNameChanged() { root.synchronize() }
        function onRadialSwitcherShowTitleChanged() { root.synchronize() }
        function onRadialSwitcherShowDotsChanged() { root.synchronize() }
        function onRadialSwitcherAnimatePageChanged() { root.synchronize() }
        function onRadialSwitcherAnimateCenterChanged() { root.synchronize() }
        function onRadialSwitcherRingModeChanged() { root.synchronize() }
        function onMaximumIconScaleChanged() { root.synchronize() }
        function onPinnedIdsChanged() { root.synchronize() }
        function onIconOverridesChanged() { root.synchronize() }
        function onRecentApplicationsEnabledChanged() { root.synchronize() }
        function onRecentApplicationsCountChanged() { root.synchronize() }
        function onRecentApplicationsPresentationChanged() { root.synchronize() }
        function onRecentApplicationsContainerLayoutChanged() { root.synchronize() }
        function onUpdateBadgeEnabledChanged() { root.synchronize() }
        function onPopupScaleChanged() { root.synchronize() }
        function onPopupIconSizeChanged() { root.synchronize() }
        function onPopupListIconSizeChanged() { root.synchronize() }
        function onPopupFanIconSizeChanged() { root.synchronize() }
        function onPopupFanRowLimitChanged() { root.synchronize() }
        function onPopupFanRowAngleChanged() { root.synchronize() }
        function onPopupFanSpeedPercentChanged() { root.synchronize() }
        function onPopupHeightPercentChanged() { root.synchronize() }
        function onMenuBackgroundOpacityChanged() { root.synchronize() }
        function onMenuBackgroundBlurEnabledChanged() { root.synchronize() }
        function onMenuShowDistributionNameChanged() { root.synchronize() }
        function onMenuShowSessionControlsChanged() { root.synchronize() }
        function onMenuPresentationChanged() { root.synchronize() }
        function onMenuApplicationOrderChanged() { root.synchronize() }
        function onMenuShowScrollBarChanged() { root.synchronize() }
        function onMenuShowLabelsChanged() { root.synchronize() }
        function onMenuShowDockChanged() { root.synchronize() }
        // The dock writes this switch live from its context menu.
        function onMenuShowDockButtonChanged() { root.synchronize() }
        function onMenuIconScaleChanged() { root.synchronize() }
        function onMenuCloseButtonPositionChanged() { root.synchronize() }
        function onMenuShortcutChanged() { root.synchronize() }
        function onMenuIgnoreShortcutInFullscreenChanged() { root.synchronize() }
        function onMenuHoverAnimationChanged() { root.synchronize() }
        function onMenuTextShadowChanged() { root.synchronize() }
        // A bulk restore emits one notification after every property settled.
        function onProfileApplied() { root.synchronize() }
    }
    readonly property Binding availableLanguagesMirror: Binding {
        target: root.draft
        property: "availableLanguages"
        value: root.settings.availableLanguages
    }
    readonly property Binding activeLanguageMirror: Binding {
        target: root.draft
        property: "activeLanguage"
        value: root.settings.activeLanguage
    }
    readonly property Connections draftChanges: Connections {
        target: root.draft
        // Reset defaults and profile import restore the draft in bulk; the
        // per-property notifications cover the two sliders.
        function onProfileApplied() { root.publishAppearancePreview() }
        function onSizePercentChanged() { root.publishAppearancePreview() }
        function onMaximumIconScaleChanged() { root.publishAppearancePreview() }
        function onMagnificationEnabledChanged() { root.publishAppearancePreview() }
        function onEdgeMarginChanged() { root.publishAppearancePreview() }
    }
}
