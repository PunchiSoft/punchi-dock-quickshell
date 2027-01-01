// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import "PunchiDefaultProfile.js" as PunchiDefaultProfile
import "PunchiControlCenterItems.js" as PunchiControlCenterItems
import "PunchiPanelItems.js" as PunchiPanelItems
import "PunchiTrayItems.js" as PunchiTrayItems
import "PunchiTrayAutoHidePolicy.js" as PunchiTrayAutoHidePolicy
import "PunchiPerformanceAlerts.js" as PerformanceAlerts
import "PunchiAudioEqualizerPolicy.js" as PunchiAudioEqualizerPolicy
import "PunchiClockPresets.js" as PunchiClockPresets
import "PunchiControlCenterGeometry.js" as PunchiControlCenterGeometry
import "PunchiDockItemIds.js" as PunchiDockItemIds
import "PunchiPanelModes.js" as PunchiPanelModes
import "PunchiPowerProfileColors.js" as PunchiPowerProfileColors
import "PunchiRecentPresentation.js" as PunchiRecentPresentation
import "PunchiScreenSelection.js" as PunchiScreenSelection
import "PunchiWeatherLocation.js" as PunchiWeatherLocation
import "PunchiWindowPreviewGeometry.js" as PunchiWindowPreviewGeometry
import "../adapters/kde"

QtObject {
    readonly property PunchiDockMetrics metrics: PunchiDockMetrics {}
    // One module owns the first-run values, the reset values and the profile
    // exchanged with the user. Every property below starts from that copy.
    readonly property var defaultProfile: PunchiDefaultProfile.fresh()
    property bool bulkChange: false
    signal profileApplied()
    property string languageMode: defaultProfile.languageMode
    onLanguageModeChanged: {
        if (languageMode !== "auto" && languageMode !== "en"
                && !/^[a-z]{2,3}(?:_[A-Z]{2})?$/.test(languageMode))
            languageMode = defaultProfile.languageMode
    }
    // Transient catalog metadata published by Native.TranslationController.
    // Deliberately omitted from snapshot() and restore().
    property var availableLanguages: []
    property string activeLanguage: "en"
    property int sizePercent: defaultProfile.sizePercent
    // Transient appearance preview owned by the settings editor. These values
    // are deliberately not part of snapshot() or restore(): the dock can show
    // the pending size and magnification before Apply without writing a profile.
    // The editor fills the values, then activates the preview, and clears it on
    // close or cancel.
    property bool appearancePreviewActive: false
    property int previewSizePercent: 0
    property real previewMaximumIconScale: 0
    property bool previewMagnificationEnabled: false
    property int previewEdgeMargin: -1
    readonly property int effectiveSizePercent: appearancePreviewActive
        && previewSizePercent > 0 ? previewSizePercent : sizePercent
    readonly property int effectiveEdgeMargin: appearancePreviewActive
        && previewEdgeMargin >= 0 ? Math.max(0, Math.min(48, Math.round(previewEdgeMargin))) : edgeMargin
    property int iconSize: Math.round(metrics.iconSize * effectiveSizePercent / 100)
    property int itemSize: iconSize + metrics.itemSize - metrics.iconSize
    property int spacing: metrics.spacing
    property int padding: metrics.padding
    property int edgeMargin: defaultProfile.edgeMargin
    onEdgeMarginChanged: {
        const clamped = Math.max(0, Math.min(48, Math.round(edgeMargin)))
        if (clamped !== edgeMargin) edgeMargin = clamped
    }
    property real surfaceRadius: metrics.surfaceRadius
    property int bottomContentPadding: metrics.bottomContentPadding
    property string dockEdge: defaultProfile.dockEdge
    // The arc unfolds from the row that faces the panel, so it needs a horizontal
    // one. The stored choice survives an edge change; only its presentation
    // follows the edge, which a return to the bottom or top restores.
    readonly property bool fanSupported: dockEdge === "bottom" || dockEdge === "top"
    property string panelMode: defaultProfile.panelMode
    onPanelModeChanged: {
        if (panelMode === "desktop") panelMode = PunchiPanelModes.normalize(panelMode)
    }
    property string screenMode: defaultProfile.screenMode
    onScreenModeChanged: if (!PunchiScreenSelection.acceptsMode(screenMode)) screenMode = "all"
    property var selectedScreens: defaultProfile.selectedScreens
    property string desktopMode: defaultProfile.desktopMode
    onDesktopModeChanged: if (!PunchiScreenSelection.acceptsTargetMode(desktopMode)) desktopMode = "all"
    property var selectedDesktops: defaultProfile.selectedDesktops
    property string activityMode: defaultProfile.activityMode
    onActivityModeChanged: if (!PunchiScreenSelection.acceptsTargetMode(activityMode)) activityMode = "all"
    property var selectedActivities: defaultProfile.selectedActivities
    property bool runningMarkersFollowDesktop: defaultProfile.runningMarkersFollowDesktop
    property bool avoidInnerEdgeAutoHide: defaultProfile.avoidInnerEdgeAutoHide
    // The optional top panel is an explicit opt-in. A stored profile that
    // predates the field restores the off default instead of inheriting
    // whatever this object held when the profile was read.
    property bool topBarEnabled: defaultProfile.topBarEnabled
    property bool notificationFallbackEnabled: defaultProfile.notificationFallbackEnabled
    property bool notificationFallbackHistoryEnabled: defaultProfile.notificationFallbackHistoryEnabled
    property string topBarVisibility: defaultProfile.topBarVisibility
    onTopBarVisibilityChanged: {
        if (["reserve", "autohide", "dodge-windows", "overlay"].indexOf(topBarVisibility) < 0)
            topBarVisibility = defaultProfile.topBarVisibility
    }
    property bool topBarOverMenu: defaultProfile.topBarOverMenu
    property string topBarScreenMode: defaultProfile.topBarScreenMode
    onTopBarScreenModeChanged: {
        if (["dock", "all", "selected"].indexOf(topBarScreenMode) < 0)
            topBarScreenMode = defaultProfile.topBarScreenMode
    }
    property var topBarSelectedScreens: defaultProfile.topBarSelectedScreens
    property string topBarDesktopMode: defaultProfile.topBarDesktopMode
    onTopBarDesktopModeChanged: {
        if (["all", "selected"].indexOf(topBarDesktopMode) < 0)
            topBarDesktopMode = defaultProfile.topBarDesktopMode
    }
    property var topBarSelectedDesktops: defaultProfile.topBarSelectedDesktops
    property string topBarActivityMode: defaultProfile.topBarActivityMode
    onTopBarActivityModeChanged: {
        if (["all", "selected"].indexOf(topBarActivityMode) < 0)
            topBarActivityMode = defaultProfile.topBarActivityMode
    }
    property var topBarSelectedActivities: defaultProfile.topBarSelectedActivities
    property string topBarOpacity: defaultProfile.topBarOpacity
    onTopBarOpacityChanged: {
        if (["adaptive", "opaque", "translucent"].indexOf(topBarOpacity) < 0)
            topBarOpacity = defaultProfile.topBarOpacity
    }
    property string topBarFloating: defaultProfile.topBarFloating
    onTopBarFloatingChanged: {
        if (["none", "applets", "panel"].indexOf(topBarFloating) < 0)
            topBarFloating = defaultProfile.topBarFloating
    }
    property bool topBarFloatingAttachOnContact: defaultProfile.topBarFloatingAttachOnContact
    property int topBarHeight: defaultProfile.topBarHeight
    onTopBarHeightChanged: if (topBarHeight < 36 || topBarHeight > 96) topBarHeight = defaultProfile.topBarHeight
    property int topBarIconSize: defaultProfile.topBarIconSize
    onTopBarIconSizeChanged: if (topBarIconSize < 16 || topBarIconSize > 40) topBarIconSize = defaultProfile.topBarIconSize
    // Clock presets. The regional format is the default; named dates fall back
    // to the short form only for display, never in the stored preference.
    property string topBarClockTimeFormat: defaultProfile.topBarClockTimeFormat
    onTopBarClockTimeFormatChanged: {
        if (!PunchiClockPresets.validTimePreset(topBarClockTimeFormat))
            topBarClockTimeFormat = defaultProfile.topBarClockTimeFormat
    }
    property string topBarClockDateFormat: defaultProfile.topBarClockDateFormat
    onTopBarClockDateFormatChanged: {
        if (!PunchiClockPresets.validDatePreset(topBarClockDateFormat))
            topBarClockDateFormat = defaultProfile.topBarClockDateFormat
    }
    property string topBarClockAlignment: defaultProfile.topBarClockAlignment
    onTopBarClockAlignmentChanged: {
        if (["center", "right"].indexOf(topBarClockAlignment) < 0)
            topBarClockAlignment = defaultProfile.topBarClockAlignment
    }
    property string topBarClockPopupMode: defaultProfile.topBarClockPopupMode
    onTopBarClockPopupModeChanged: {
        if (["balloon", "calendar"].indexOf(topBarClockPopupMode) < 0)
            topBarClockPopupMode = defaultProfile.topBarClockPopupMode
    }
    property bool topBarClockShowCpuPill: defaultProfile.topBarClockShowCpuPill
    property bool topBarClockShowMediaPill: defaultProfile.topBarClockShowMediaPill
    property bool topBarClockMediaSpectrumEnabled: defaultProfile.topBarClockMediaSpectrumEnabled
    property bool topBarClockMediaSpectrumMulticolor: defaultProfile.topBarClockMediaSpectrumMulticolor
    property string topBarClockMediaArtworkStyle: defaultProfile.topBarClockMediaArtworkStyle
    onTopBarClockMediaArtworkStyleChanged: {
        if (["rounded", "cassette", "cd"].indexOf(topBarClockMediaArtworkStyle) < 0)
            topBarClockMediaArtworkStyle = defaultProfile.topBarClockMediaArtworkStyle
    }
    property string topBarClockMediaLayout: defaultProfile.topBarClockMediaLayout
    onTopBarClockMediaLayoutChanged: {
        if (["classic", "sideArtwork"].indexOf(topBarClockMediaLayout) < 0)
            topBarClockMediaLayout = defaultProfile.topBarClockMediaLayout
    }
    property bool topBarClockMediaEqualizerEnabled: defaultProfile.topBarClockMediaEqualizerEnabled
    property var topBarPerformanceAlerts: ({})
    onTopBarPerformanceAlertsChanged: {
        if (!PerformanceAlerts.valid(topBarPerformanceAlerts))
            topBarPerformanceAlerts = ({})
    }
    property var topBarMediaEqProfiles: ({})
    onTopBarMediaEqProfilesChanged: {
        if (!PunchiAudioEqualizerPolicy.validProfilesMap(topBarMediaEqProfiles))
            topBarMediaEqProfiles = PunchiAudioEqualizerPolicy.normalizeProfilesMap(topBarMediaEqProfiles)
    }
    property string topBarMediaEqColorMode: defaultProfile.topBarMediaEqColorMode
    onTopBarMediaEqColorModeChanged: {
        if (!PunchiAudioEqualizerPolicy.validColorMode(topBarMediaEqColorMode))
            topBarMediaEqColorMode = defaultProfile.topBarMediaEqColorMode
    }
    property string topBarMediaEqCustomColor: defaultProfile.topBarMediaEqCustomColor
    onTopBarMediaEqCustomColorChanged: {
        if (!PunchiAudioEqualizerPolicy.validHexColor(topBarMediaEqCustomColor))
            topBarMediaEqCustomColor = defaultProfile.topBarMediaEqCustomColor
    }
    property bool audioPrecautionsShown: defaultProfile.audioPrecautionsShown
    property bool audioWarningsEnabled: defaultProfile.audioWarningsEnabled
    function setTopBarMediaEqProfile(nodeName: string, enabled: bool, preset: string, gains: var): bool {
        const key = String(nodeName || "").trim()
        if (!PunchiAudioEqualizerPolicy.validNodeName(key))
            return false
        const existing = Object.prototype.hasOwnProperty.call(topBarMediaEqProfiles, key)
            ? PunchiAudioEqualizerPolicy.normalizeProfileEntry(topBarMediaEqProfiles[key])
            : null
        return setTopBarMediaEqSoundProfile(
            key,
            enabled,
            preset,
            gains,
            existing ? existing.soundMode : PunchiAudioEqualizerPolicy.defaultSoundMode,
            existing ? existing.intensity : PunchiAudioEqualizerPolicy.defaultIntensity)
    }
    function setTopBarMediaEqSoundProfile(nodeName: string, enabled: bool, preset: string, gains: var, soundMode: string, intensity: int): bool {
        const key = String(nodeName || "").trim()
        if (!PunchiAudioEqualizerPolicy.validNodeName(key))
            return false
        const next = PunchiAudioEqualizerPolicy.normalizeProfilesMap(topBarMediaEqProfiles)
        if (!Object.prototype.hasOwnProperty.call(next, key)
                && Object.keys(next).length >= PunchiAudioEqualizerPolicy.maximumProfiles)
            return false
        const normGains = PunchiAudioEqualizerPolicy.normalizeGains(gains)
        const normPreset = PunchiAudioEqualizerPolicy.validPreset(preset)
            ? preset : PunchiAudioEqualizerPolicy.detectPreset(normGains)
        const prior = Object.prototype.hasOwnProperty.call(next, key) ? next[key] : null
        const normMode = PunchiAudioEqualizerPolicy.normalizeSoundMode(soundMode)
        const normIntensity = PunchiAudioEqualizerPolicy.clampIntensity(intensity)
        next[key] = {
            enabled: enabled === true,
            preset: normPreset,
            gains: normGains,
            soundMode: normMode,
            intensity: normIntensity
        }
        if (normMode === "off" && prior) {
            const remembered = prior.soundMode === "off" ? prior.lastSoundMode : prior.soundMode
            if (remembered)
                next[key].lastSoundMode = remembered
        }
        if (JSON.stringify(next) === JSON.stringify(topBarMediaEqProfiles))
            return false
        topBarMediaEqProfiles = next
        return true
    }
    property bool topBarClockShowWeatherPill: defaultProfile.topBarClockShowWeatherPill
    property string topBarWeatherUnit: defaultProfile.topBarWeatherUnit
    onTopBarWeatherUnitChanged: {
        if (!PunchiWeatherLocation.validUnit(topBarWeatherUnit))
            topBarWeatherUnit = defaultProfile.topBarWeatherUnit
    }
    property var topBarWeatherLocation: PunchiWeatherLocation.defaultLocation()
    onTopBarWeatherLocationChanged: {
        if (!PunchiWeatherLocation.validLocation(topBarWeatherLocation)) {
            topBarWeatherLocation = PunchiWeatherLocation.defaultLocation()
            return
        }
        const normalized = PunchiWeatherLocation.normalizeLocation(topBarWeatherLocation)
        if (JSON.stringify(normalized) !== JSON.stringify(topBarWeatherLocation))
            topBarWeatherLocation = normalized
    }
    property bool topBarShowBatteryPercentage: defaultProfile.topBarShowBatteryPercentage
    property bool topBarBrightnessOsdVisible: defaultProfile.topBarBrightnessOsdVisible
    property bool topBarCalendarHolidaysEnabled: defaultProfile.topBarCalendarHolidaysEnabled
    property string topBarCalendarHolidayRegion: defaultProfile.topBarCalendarHolidayRegion
    onTopBarCalendarHolidayRegionChanged: {
        const value = topBarCalendarHolidayRegion
        if (typeof value !== "string" || value.trim().length === 0 || value.length > 32
                || /[\u0000-\u001f\u007f\/\\]/.test(value) || value.indexOf("..") >= 0) {
            topBarCalendarHolidayRegion = defaultProfile.topBarCalendarHolidayRegion
        }
    }
    property bool topBarPowerProfileColorEnabled: defaultProfile.topBarPowerProfileColorEnabled
    property string topBarPowerSaverColor: defaultProfile.topBarPowerSaverColor
    onTopBarPowerSaverColorChanged: {
        if (!PunchiPowerProfileColors.validColor(topBarPowerSaverColor))
            topBarPowerSaverColor = defaultProfile.topBarPowerSaverColor
    }
    property string topBarBalancedColor: defaultProfile.topBarBalancedColor
    onTopBarBalancedColorChanged: {
        if (!PunchiPowerProfileColors.validColor(topBarBalancedColor))
            topBarBalancedColor = defaultProfile.topBarBalancedColor
    }
    property string topBarPerformanceColor: defaultProfile.topBarPerformanceColor
    onTopBarPerformanceColorChanged: {
        if (!PunchiPowerProfileColors.validColor(topBarPerformanceColor))
            topBarPerformanceColor = defaultProfile.topBarPerformanceColor
    }
    property bool topBarThirdPartyTrayEnabled: defaultProfile.topBarThirdPartyTrayEnabled
    property bool topBarTrayAutoHideEnabled: defaultProfile.topBarTrayAutoHideEnabled
    property string topBarTrayRevealAnimation: defaultProfile.topBarTrayRevealAnimation
    onTopBarTrayRevealAnimationChanged: {
        if (!PunchiTrayAutoHidePolicy.validRevealAnimation(topBarTrayRevealAnimation))
            topBarTrayRevealAnimation = defaultProfile.topBarTrayRevealAnimation
    }
    property var topBarTrayItemModes: ({})
    onTopBarTrayItemModesChanged: {
        if (!PunchiTrayItems.valid(topBarTrayItemModes))
            topBarTrayItemModes = PunchiTrayItems.normalize(topBarTrayItemModes)
    }
    function setTopBarTrayItemMode(appKey: string, mode: string): bool {
        const key = PunchiTrayItems.normalizeKey(appKey, "")
        if (key.length === 0 || PunchiTrayItems.modes.indexOf(mode) < 0)
            return false
        const next = PunchiTrayItems.normalize(topBarTrayItemModes)
        if (mode === "auto") {
            delete next[key]
        } else {
            if (!Object.prototype.hasOwnProperty.call(next, key)
                    && Object.keys(next).length >= PunchiTrayItems.maximumEntries)
                return false
            next[key] = mode
        }
        if (JSON.stringify(next) === JSON.stringify(topBarTrayItemModes))
            return false
        topBarTrayItemModes = next
        return true
    }
    // The menu trigger's preference is kept even when the active theme cannot
    // resolve it; the view and preview fall back to start-here-kde.
    property string topBarMenuButtonIcon: defaultProfile.topBarMenuButtonIcon
    onTopBarMenuButtonIconChanged: {
        const maximum = PunchiDefaultProfile.limits.menuButtonIconName.maximum
        if (!PunchiDockItemIds.validIconName(topBarMenuButtonIcon)
                || topBarMenuButtonIcon.length > maximum)
            topBarMenuButtonIcon = defaultProfile.topBarMenuButtonIcon
    }
    property bool topBarMenuButtonShowText: defaultProfile.topBarMenuButtonShowText
    property string topBarMenuButtonText: defaultProfile.topBarMenuButtonText
    onTopBarMenuButtonTextChanged: {
        const maximum = PunchiDefaultProfile.limits.menuButtonText.maximum
        if (topBarMenuButtonText.length > maximum
                || /[\u0000-\u001f\u007f]/.test(topBarMenuButtonText))
            topBarMenuButtonText = defaultProfile.topBarMenuButtonText
    }
    // The stored mode is the last explicit profile; Custom is an independent
    // switch so turning it off returns to that profile and keeps the percentage.
    property bool controlCenterKeepOpen: defaultProfile.controlCenterKeepOpen
    property var controlCenterPinnedApps: []
    onControlCenterPinnedAppsChanged: {
        if (!PunchiControlCenterItems.validQuickApps(controlCenterPinnedApps))
            controlCenterPinnedApps = PunchiControlCenterItems.normalizeQuickApps(controlCenterPinnedApps)
    }
    function addControlCenterApp(desktopId: string): bool {
        const clean = String(desktopId || "").trim()
        if (!PunchiControlCenterItems.validQuickAppId(clean)) return false
        const current = Array.isArray(controlCenterPinnedApps) ? controlCenterPinnedApps : []
        if (current.indexOf(clean) >= 0 || current.length >= PunchiControlCenterItems.maximumQuickApps)
            return false
        controlCenterPinnedApps = current.concat([clean])
        return true
    }
    function removeControlCenterApp(desktopId: string): bool {
        const clean = String(desktopId || "").trim()
        const current = Array.isArray(controlCenterPinnedApps) ? controlCenterPinnedApps : []
        const next = current.filter(id => id !== clean)
        if (next.length === current.length) return false
        controlCenterPinnedApps = next
        return true
    }
    property string controlCenterLayout: defaultProfile.controlCenterLayout
    onControlCenterLayoutChanged: {
        if (!PunchiControlCenterGeometry.validLayout(controlCenterLayout))
            controlCenterLayout = defaultProfile.controlCenterLayout
    }
    property var panelItemModes: ({})
    onPanelItemModesChanged: {
        if (!PunchiPanelItems.valid(panelItemModes)) panelItemModes = ({})
    }
    property bool panelShowAll: false
    property var controlCenterItemModes: ({})
    onControlCenterItemModesChanged: {
        if (!PunchiControlCenterItems.valid(controlCenterItemModes))
            controlCenterItemModes = ({})
    }
    property bool controlCenterShowAll: false
    property string controlCenterMode: defaultProfile.controlCenterMode
    onControlCenterModeChanged: if (!PunchiControlCenterGeometry.validMode(controlCenterMode))
        controlCenterMode = defaultProfile.controlCenterMode
    property bool controlCenterCustom: defaultProfile.controlCenterCustom
    property int controlCenterScale: defaultProfile.controlCenterScale
    onControlCenterScaleChanged: {
        const range = PunchiDefaultProfile.limits.controlCenterScale
        if (controlCenterScale < range.minimum || controlCenterScale > range.maximum)
            controlCenterScale = defaultProfile.controlCenterScale
    }
    property bool magnificationEnabled: defaultProfile.magnificationEnabled
    // The dock consumes this switch while the editor is open, so dragging the
    // zoom control down to 100 % also previews the disabled wave.
    readonly property bool effectiveMagnificationEnabled: appearancePreviewActive
        ? previewMagnificationEnabled : magnificationEnabled
    property string windowPreviewGeometry: defaultProfile.windowPreviewGeometry
    onWindowPreviewGeometryChanged: if (!PunchiWindowPreviewGeometry.validGeometry(windowPreviewGeometry))
        windowPreviewGeometry = defaultProfile.windowPreviewGeometry
    property bool windowPreviewShowArrows: defaultProfile.windowPreviewShowArrows
    property bool reducedMotion: defaultProfile.reducedMotion
    property bool bounceEnabled: defaultProfile.bounceEnabled
    property string windowMinimizeReaction: defaultProfile.windowMinimizeReaction
    onWindowMinimizeReactionChanged: {
        if (["none", "slowBounce", "lateralRipple"].indexOf(windowMinimizeReaction) < 0)
            windowMinimizeReaction = defaultProfile.windowMinimizeReaction
    }
    property string minimizeEffect: defaultProfile.minimizeEffect
    onMinimizeEffectChanged: {
        if (["system", "none", "squash", "magiclamp"].indexOf(minimizeEffect) < 0)
            minimizeEffect = defaultProfile.minimizeEffect
    }
    property string radialSwitcherSize: defaultProfile.radialSwitcherSize
    onRadialSwitcherSizeChanged: {
        if (["small", "normal", "large"].indexOf(radialSwitcherSize) < 0)
            radialSwitcherSize = defaultProfile.radialSwitcherSize
    }
    property int radialSwitcherCapacity: defaultProfile.radialSwitcherCapacity
    onRadialSwitcherCapacityChanged: {
        if ([6, 8, 10].indexOf(radialSwitcherCapacity) < 0)
            radialSwitcherCapacity = defaultProfile.radialSwitcherCapacity
    }
    property string radialSwitcherHoverAnimation: defaultProfile.radialSwitcherHoverAnimation
    onRadialSwitcherHoverAnimationChanged: {
        if (["none", "individual", "pulse", "bounce", "radialHop"].indexOf(radialSwitcherHoverAnimation) < 0)
            radialSwitcherHoverAnimation = defaultProfile.radialSwitcherHoverAnimation
    }
    property bool radialSwitcherShowAppName: defaultProfile.radialSwitcherShowAppName
    property bool radialSwitcherShowTitle: defaultProfile.radialSwitcherShowTitle
    property bool radialSwitcherShowDots: defaultProfile.radialSwitcherShowDots
    property bool radialSwitcherAnimatePage: defaultProfile.radialSwitcherAnimatePage
    property bool radialSwitcherAnimateCenter: defaultProfile.radialSwitcherAnimateCenter
    property string radialSwitcherRingMode: defaultProfile.radialSwitcherRingMode
    onRadialSwitcherRingModeChanged: {
        if (["fixed", "rotating"].indexOf(radialSwitcherRingMode) < 0)
            radialSwitcherRingMode = defaultProfile.radialSwitcherRingMode
    }
    property bool recentApplicationsEnabled: defaultProfile.recentApplicationsEnabled
    property int recentApplicationsCount: defaultProfile.recentApplicationsCount
    property string recentApplicationsPresentation: defaultProfile.recentApplicationsPresentation
    onRecentApplicationsPresentationChanged: {
        if (!PunchiRecentPresentation.validPresentation(recentApplicationsPresentation))
            recentApplicationsPresentation = defaultProfile.recentApplicationsPresentation
    }
    property string recentApplicationsContainerLayout: defaultProfile.recentApplicationsContainerLayout
    onRecentApplicationsContainerLayoutChanged: {
        if (!PunchiRecentPresentation.validContainerLayout(recentApplicationsContainerLayout))
            recentApplicationsContainerLayout = defaultProfile.recentApplicationsContainerLayout
    }
    property bool updateBadgeEnabled: defaultProfile.updateBadgeEnabled
    // Fullscreen menu. The opacity keeps the original floor so the desktop never
    // shows through enough to make the grid unreadable, and the icon scale stays
    // inside the range the tile can render without upscaling.
    property real menuBackgroundOpacity: defaultProfile.menuBackgroundOpacity
    property bool menuBackgroundBlurEnabled: defaultProfile.menuBackgroundBlurEnabled
    property bool menuShowDistributionName: defaultProfile.menuShowDistributionName
    property bool menuShowSessionControls: defaultProfile.menuShowSessionControls
    // Two header presentations: the reference one and the compact two-island
    // stage. An imported value outside the pair falls back to the default, so the
    // menu always renders a known presentation.
    property string menuPresentation: defaultProfile.menuPresentation
    onMenuPresentationChanged: {
        if (["normal", "compact"].indexOf(menuPresentation) < 0)
            menuPresentation = defaultProfile.menuPresentation
    }
    property string menuApplicationOrder: defaultProfile.menuApplicationOrder
    property bool menuShowScrollBar: defaultProfile.menuShowScrollBar
    property bool menuShowLabels: defaultProfile.menuShowLabels
    property bool menuTextShadow: defaultProfile.menuTextShadow
    property bool menuShowDock: defaultProfile.menuShowDock
    property bool menuShowDockButton: defaultProfile.menuShowDockButton
    property real menuIconScale: defaultProfile.menuIconScale
    property string menuCloseButtonPosition: defaultProfile.menuCloseButtonPosition
    // A portable QKeySequence string. Empty disables the global shortcut; the
    // bound leaves room for every modifier combination without accepting
    // control characters from an imported profile.
    property string menuShortcut: defaultProfile.menuShortcut
    property bool menuIgnoreShortcutInFullscreen: defaultProfile.menuIgnoreShortcutInFullscreen
    onMenuShortcutChanged: {
        if (typeof menuShortcut !== "string" || menuShortcut.length > 256
                || /[\u0000-\u001f\u007f]/.test(menuShortcut))
            menuShortcut = defaultProfile.menuShortcut
    }
    property string menuHoverAnimation: defaultProfile.menuHoverAnimation
    onMenuApplicationOrderChanged: {
        if (["categories", "alphabetical", "manual"].indexOf(menuApplicationOrder) < 0)
            menuApplicationOrder = defaultProfile.menuApplicationOrder
    }
    onMenuHoverAnimationChanged: {
        if (["none", "individual", "pulse", "bounce", "hop"].indexOf(menuHoverAnimation) < 0)
            menuHoverAnimation = defaultProfile.menuHoverAnimation
    }
    onMenuCloseButtonPositionChanged: {
        if (["left", "right", "hidden"].indexOf(menuCloseButtonPosition) < 0)
            menuCloseButtonPosition = defaultProfile.menuCloseButtonPosition
    }
    // Popup presentation for the folder containers. The dock menus share the
    // same visual language but keep the platform sizes. The scale multiplies the
    // row and cell sizes, the first icon size is the base glyph of a folder grid,
    // the next two size the rows and the arc, and the height percent is how much
    // of the host a popup may cover before its content scrolls.
    property real popupScale: defaultProfile.popupScale
    // Zero means the theme's large icon, so a profile that never chose a size
    // follows the platform.
    property int popupIconSize: defaultProfile.popupIconSize
    property int popupHeightPercent: defaultProfile.popupHeightPercent
    // The list/detail and fan glyphs are chosen separately: fan rows sit 1.33
    // icons apart, so a size that reads well in the grid crowds the arc. Zero
    // means the theme's token for that presentation.
    property int popupListIconSize: defaultProfile.popupListIconSize
    property int popupFanIconSize: defaultProfile.popupFanIconSize
    // Shape shared by every fan: the most items it shows while the screen has
    // room, and the degrees each row adds to the arc, negative to the left.
    property int popupFanRowLimit: defaultProfile.popupFanRowLimit
    property real popupFanRowAngle: defaultProfile.popupFanRowAngle
    // Speed of the fan's opening and closing, on top of the global KDE speed.
    property int popupFanSpeedPercent: defaultProfile.popupFanSpeedPercent
    readonly property var popupFanRowLimits: PunchiDefaultProfile.limits.popupFanRowLimit
    readonly property var popupFanRowAngles: PunchiDefaultProfile.limits.popupFanRowAngle
    readonly property var popupFanSpeeds: PunchiDefaultProfile.limits.popupFanSpeedPercent
    // One range per presentation, shared by the settings sliders and the record
    // validation so a stored value can never be one a slider cannot show.
    readonly property int popupIconSizeMinimum: PunchiDefaultProfile.limits.popupIconSize.minimum
    readonly property int popupGridIconSizeMaximum: PunchiDefaultProfile.limits.popupIconSize.maximum
    readonly property int popupListIconSizeMaximum: PunchiDefaultProfile.limits.popupListIconSize.maximum
    readonly property int popupFanIconSizeMaximum: PunchiDefaultProfile.limits.popupFanIconSize.maximum
    property var pinnedIds: defaultProfile.pinnedIds
    // Folder containers owned by this profile. An empty path asks the native
    // folder model for the standard location of its built-in id: Home uses
    // QStandardPaths::HomeLocation, Downloads uses DownloadLocation. Home
    // lists only the standard KDE/XDG user folders at its root. The built-in
    // Downloads container keeps its historical item id; containers added later
    // use item:folder:<id>.
    property var containers: defaultProfile.containers
    // Icon chosen in the item editor for a pinned application. The catalog keeps
    // owning the desktop-entry icon; this map only overrides its presentation.
    property var iconOverrides: defaultProfile.iconOverrides
    // Compatibility accessor for existing scripts and schema-3/4 profiles.
    // Container layout is stored on each item; this mirrors the built-in one.
    property string downloadsView: defaultProfile.downloadsView
    onDownloadsViewChanged: setContainerLayout("item:downloads", downloadsView)
    onContainersChanged: {
        const downloads = container("item:downloads")
        if (downloads && PunchiDockItemIds.validLayout(downloads.layout)
                && downloadsView !== downloads.layout)
            downloadsView = downloads.layout
    }
    property real maximumIconScale: defaultProfile.maximumIconScale
    readonly property real effectiveMaximumIconScale: appearancePreviewActive
        && previewMaximumIconScale > 0 ? previewMaximumIconScale : maximumIconScale
    readonly property PunchiMotionPreferences desktopMotion: PunchiMotionPreferences {}
    readonly property bool effectiveReducedMotion: reducedMotion || desktopMotion.reducedMotion
    readonly property int clickDuration: bounceEnabled ? desktopMotion.clickDuration : 0
    readonly property int waveEnterDuration: desktopMotion.enterDuration
    readonly property int waveLeaveDuration: desktopMotion.leaveDuration
    readonly property int slideDuration: desktopMotion.slideDuration

    // One place that turns a stored record into the complete shape, so a new
    // container field never has to be repeated in every setter.
    function containerRecord(entry, patch): var {
        const next = {id: entry.id, path: entry.path, title: entry.title, icon: entry.icon,
            layout: entry.layout || "grid", sortMode: entry.sortMode || "modified",
            browseSubfolders: entry.browseSubfolders !== false,
            memoryMode: PunchiDockItemIds.validMemoryMode(entry.memoryMode) ? entry.memoryMode : "none",
            hiddenEntries: Array.isArray(entry.hiddenEntries) ? entry.hiddenEntries : []}
        if (patch) Object.assign(next, patch)
        return next
    }
    function container(appId): var {
        const id = containerIdOf(appId)
        if (id.length === 0) return null
        for (const entry of containers) if (entry.id === id) return entry
        return null
    }
    // Presentation a container really uses. A vertical panel has no near row to
    // unfold from, so a stored fan is presented as Grid without rewriting it.
    function effectiveContainerLayout(appId): string {
        const entry = container(appId)
        const layout = entry && entry.layout ? String(entry.layout) : "grid"
        return layout === "fan" && !fanSupported ? "grid" : layout
    }
    // The recent container stores the same views as a folder container, so a
    // vertical dock presents its stored fan as Grid without rewriting it.
    readonly property string effectiveRecentApplicationsLayout: {
        const layout = PunchiRecentPresentation.normalizeContainerLayout(recentApplicationsContainerLayout)
        return layout === "fan" && !fanSupported ? "grid" : layout
    }
    function containerIdOf(appId): string {
        // The built-in Downloads container keeps its historical item id.
        return appId === "item:downloads" ? "downloads" : PunchiDockItemIds.containerId(appId)
    }
    // One owner for the persisted pin order. Every surface adds and removes
    // through these two functions, so the 32-item limit and the rule that Trash
    // stays last cannot drift between the dock context, the Add Item page and
    // the in-app pin actions.
    function addPinnedId(appId: string): bool {
        if (!PunchiDockItemIds.valid(appId) || pinnedIds.indexOf(appId) >= 0
                || pinnedIds.length >= PunchiDockItemIds.maximumPins) return false
        const next = pinnedIds.slice()
        const trash = next.indexOf("item:trash")
        if (trash >= 0) next.splice(trash, 0, appId)
        else next.push(appId)
        pinnedIds = next
        return true
    }
    function removePinnedId(appId: string): bool {
        if (pinnedIds.indexOf(appId) < 0) return false
        pinnedIds = pinnedIds.filter(id => id !== appId)
        return true
    }
    function addContainer(path: string, title: string, icon: string, layout): string {
        if (layout === undefined) layout = "grid"
        if (containers.length >= PunchiDockItemIds.maximumPins) return ""
        if (!PunchiDockItemIds.validContainerPath(path)) return ""
        if (!PunchiDockItemIds.validContainerTitle(title)) return ""
        if (!PunchiDockItemIds.validContainerIcon(icon)) return ""
        if (!PunchiDockItemIds.validLayout(layout)) return ""
        // Built-in containers do not consume the first user slug, so the first
        // added folder in a fresh profile stays folder-1.
        let suffix = 1
        while (containers.some(entry => entry.id === "folder-" + suffix)) ++suffix
        const id = "folder-" + suffix
        containers = containers.concat([{id, path, title, icon: icon.length > 0 ? icon : "folder", layout,
            sortMode: "modified", browseSubfolders: true, memoryMode: "none", hiddenEntries: []}])
        return "item:folder:" + id
    }
    function removeContainer(appId: string): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || id === "downloads" || id === "home") return false
        const next = containers.filter(entry => entry.id !== id)
        if (next.length === containers.length) return false
        containers = next
        return true
    }
    function setContainerPath(appId: string, path: string): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || !PunchiDockItemIds.validContainerPath(path)) return false
        let changed = false
        containers = containers.map(entry => {
            if (entry.id !== id || entry.path === path) return entry
            changed = true
            return containerRecord(entry, {path})
        })
        return changed
    }
    function setContainerLayout(appId: string, layout: string): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || !PunchiDockItemIds.validLayout(layout)) return false
        let found = false
        containers = containers.map(entry => {
            if (entry.id !== id) return entry
            found = true
            if (entry.layout === layout) return entry
            return containerRecord(entry, {layout})
        })
        return found
    }

    function setContainerBrowseSubfolders(appId: string, enabled: bool): bool {
        const id = containerIdOf(appId)
        if (id.length === 0) return false
        let changed = false
        containers = containers.map(entry => {
            if (entry.id !== id || (entry.browseSubfolders !== false) === enabled) return entry
            changed = true
            return containerRecord(entry, {browseSubfolders: enabled})
        })
        return changed
    }

    function setContainerMemoryMode(appId: string, mode: string): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || !PunchiDockItemIds.validMemoryMode(mode)) return false
        let changed = false
        containers = containers.map(entry => {
            if (entry.id !== id || containerRecord(entry).memoryMode === mode) return entry
            changed = true
            return containerRecord(entry, {memoryMode: mode})
        })
        return changed
    }
    function containerMemoryMode(appId: string): string {
        const entry = container(appId)
        return entry && PunchiDockItemIds.validMemoryMode(entry.memoryMode) ? entry.memoryMode : "none"
    }

    // A container enters the subfolders it lists only while its owner keeps the
    // switch on; the fan never enters them, whatever the switch says.
    function containerBrowseSubfolders(appId: string): bool {
        const entry = container(appId)
        return !entry || entry.browseSubfolders !== false
    }

    function iconOverride(appId: string): string {
        const name = iconOverrides ? iconOverrides[appId] : ""
        return typeof name === "string" ? name : ""
    }
    function setIconOverride(appId: string, iconName: string): bool {
        if (!PunchiDockItemIds.valid(appId) || !PunchiDockItemIds.validIconName(iconName)) return false
        const next = Object.assign({}, iconOverrides)
        if (iconName.length === 0) {
            if (!(appId in next)) return false
            delete next[appId]
        } else {
            if (next[appId] === iconName) return false
            next[appId] = iconName
        }
        iconOverrides = next
        return true
    }

    function setContainerSortMode(appId: string, sortMode: string): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || ["name", "size", "modified", "created", "kind"].indexOf(sortMode) < 0) return false
        let found = false
        containers = containers.map(entry => {
            if (entry.id !== id) return entry
            found = true
            if (entry.sortMode === sortMode) return entry
            return containerRecord(entry, {sortMode})
        })
        return found
    }

    // Entries the popup must skip, by name inside the container folder.
    // Everything else is shown, so files that arrive later need no new choice.
    function containerHiddenEntries(appId): var {
        const entry = container(appId)
        return entry && Array.isArray(entry.hiddenEntries) ? entry.hiddenEntries : []
    }
    function setContainerHiddenEntries(appId: string, names): bool {
        const id = containerIdOf(appId)
        if (id.length === 0 || !PunchiDockItemIds.validHiddenEntries(names)) return false
        const normalized = PunchiDockItemIds.normalizeHiddenEntries(names)
        let changed = false
        containers = containers.map(entry => {
            if (entry.id !== id) return entry
            const current = Array.isArray(entry.hiddenEntries) ? entry.hiddenEntries : []
            if (JSON.stringify(current) === JSON.stringify(normalized)) return entry
            changed = true
            return containerRecord(entry, {hiddenEntries: normalized})
        })
        return changed
    }

    function snapshot(): var {
        return {version: 24, languageMode, downloadsView, containers, dockEdge, edgeMargin, panelMode, screenMode, selectedScreens,
            desktopMode, selectedDesktops, activityMode, selectedActivities, runningMarkersFollowDesktop,
            avoidInnerEdgeAutoHide, topBarEnabled, notificationFallbackEnabled,
            notificationFallbackHistoryEnabled, topBarVisibility, topBarOverMenu,
            topBarScreenMode, topBarSelectedScreens, topBarDesktopMode, topBarSelectedDesktops,
            topBarActivityMode, topBarSelectedActivities, topBarOpacity, topBarFloating,
            topBarFloatingAttachOnContact,
            topBarHeight, topBarIconSize, topBarClockTimeFormat, topBarClockDateFormat,
            topBarClockAlignment, topBarClockPopupMode, topBarClockShowCpuPill, topBarClockShowMediaPill,
            topBarClockMediaSpectrumEnabled, topBarClockMediaSpectrumMulticolor,
            topBarClockMediaArtworkStyle, topBarClockMediaLayout, topBarClockMediaEqualizerEnabled,
            topBarPerformanceAlerts, topBarMediaEqProfiles, topBarMediaEqColorMode, topBarMediaEqCustomColor,
            audioWarningsEnabled, audioPrecautionsShown,
            topBarClockShowWeatherPill, topBarWeatherUnit, topBarWeatherLocation,
            topBarPowerProfileColorEnabled, topBarPowerSaverColor, topBarBalancedColor, topBarPerformanceColor,
            topBarThirdPartyTrayEnabled, topBarTrayItemModes, topBarTrayAutoHideEnabled,
            topBarTrayRevealAnimation, topBarShowBatteryPercentage,
            topBarBrightnessOsdVisible, topBarCalendarHolidaysEnabled, topBarCalendarHolidayRegion,
            topBarMenuButtonIcon, topBarMenuButtonShowText,
            topBarMenuButtonText, controlCenterKeepOpen, controlCenterPinnedApps, panelItemModes, panelShowAll, controlCenterLayout, controlCenterItemModes, controlCenterShowAll, controlCenterMode, controlCenterCustom, controlCenterScale,
            sizePercent, magnificationEnabled, windowPreviewGeometry, windowPreviewShowArrows,
            reducedMotion, bounceEnabled, windowMinimizeReaction, minimizeEffect,
            radialSwitcherSize, radialSwitcherCapacity, radialSwitcherHoverAnimation,
            radialSwitcherShowAppName, radialSwitcherShowTitle, radialSwitcherShowDots,
            radialSwitcherAnimatePage, radialSwitcherAnimateCenter, radialSwitcherRingMode, maximumIconScale, pinnedIds, iconOverrides, recentApplicationsEnabled,
            recentApplicationsCount, recentApplicationsPresentation, recentApplicationsContainerLayout,
            updateBadgeEnabled, popupScale, popupIconSize, popupListIconSize, popupFanIconSize,
            popupFanRowLimit, popupFanRowAngle, popupFanSpeedPercent,
            popupHeightPercent, menuBackgroundOpacity, menuBackgroundBlurEnabled,
            menuShowDistributionName, menuShowSessionControls, menuPresentation, menuApplicationOrder, menuShowScrollBar,
            menuShowLabels, menuShowDock, menuShowDockButton, menuIconScale,
            menuCloseButtonPosition, menuShortcut, menuIgnoreShortcutInFullscreen, menuHoverAnimation, menuTextShadow}
    }
    function validPopupIconSize(value, maximum): bool {
        return value === 0 || (Number.isInteger(value) && value >= popupIconSizeMinimum
            && value <= maximum)
    }
    function restore(data: var): bool {
        // A restore sets many properties. The guard lets the store write the
        // resulting profile once instead of once per property, and it keeps a
        // failed restore from producing a write at all.
        bulkChange = true
        let applied = false
        try {
            if (!data || [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24].indexOf(data.version) < 0) return false
            if (typeof data.languageMode === "string"
                    && (data.languageMode === "auto" || data.languageMode === "en"
                        || /^[a-z]{2,3}(?:_[A-Z]{2})?$/.test(data.languageMode)))
                languageMode = data.languageMode
            else if (data.languageMode === undefined)
                languageMode = defaultProfile.languageMode
            const hasLegacyDownloadsView = PunchiDockItemIds.validLayout(data.downloadsView)
            const legacyDownloadsView = hasLegacyDownloadsView ? data.downloadsView : downloadsView
            if (PunchiDockItemIds.validStoredContainers(data.containers)) {
                containers = data.containers.map(entry => ({id: entry.id, path: entry.path,
                    title: entry.title, icon: PunchiDockItemIds.sanitizeContainerIcon(entry.icon),
                    layout: PunchiDockItemIds.validLayout(entry.layout)
                        ? entry.layout : (entry.id === "downloads"
                            ? (hasLegacyDownloadsView ? legacyDownloadsView : "grid") : "grid"),
                    sortMode: data.version >= 6 && ["name", "size", "modified", "created", "kind"].indexOf(entry.sortMode) >= 0
                        ? entry.sortMode : "modified",
                    browseSubfolders: entry.browseSubfolders !== false,
                    memoryMode: PunchiDockItemIds.validMemoryMode(entry.memoryMode) ? entry.memoryMode : "none",
                    hiddenEntries: data.version >= 9 && PunchiDockItemIds.validHiddenEntries(entry.hiddenEntries)
                        ? PunchiDockItemIds.normalizeHiddenEntries(entry.hiddenEntries) : []}))
            } else if (hasLegacyDownloadsView && legacyDownloadsView !== downloadsView) {
                setContainerLayout("item:downloads", legacyDownloadsView)
            }
            if (["bottom", "left", "right"].indexOf(data.dockEdge) >= 0) dockEdge = data.dockEdge
            else if (data.dockEdge === undefined) dockEdge = defaultProfile.dockEdge
            if (Number.isInteger(data.edgeMargin) && data.edgeMargin >= 0 && data.edgeMargin <= 48)
                edgeMargin = data.edgeMargin
            else if (data.edgeMargin === undefined) edgeMargin = defaultProfile.edgeMargin
            if (PunchiPanelModes.accepts(data.panelMode)) panelMode = PunchiPanelModes.normalize(data.panelMode)
            if (PunchiScreenSelection.acceptsMode(data.screenMode)) screenMode = data.screenMode
            if (PunchiScreenSelection.validSelection(data.selectedScreens))
                selectedScreens = PunchiScreenSelection.normalizeSelection(data.selectedScreens)
            if (PunchiScreenSelection.acceptsTargetMode(data.desktopMode)) desktopMode = data.desktopMode
            if (PunchiScreenSelection.validSelection(data.selectedDesktops))
                selectedDesktops = PunchiScreenSelection.normalizeSelection(data.selectedDesktops)
            if (PunchiScreenSelection.acceptsTargetMode(data.activityMode)) activityMode = data.activityMode
            if (PunchiScreenSelection.validSelection(data.selectedActivities))
                selectedActivities = PunchiScreenSelection.normalizeSelection(data.selectedActivities)
            if (typeof data.runningMarkersFollowDesktop === "boolean")
                runningMarkersFollowDesktop = data.runningMarkersFollowDesktop
            if (typeof data.avoidInnerEdgeAutoHide === "boolean")
                avoidInnerEdgeAutoHide = data.avoidInnerEdgeAutoHide
            // Round-trip contract: an absent or non-boolean field means off, so
            // an old profile never leaves a previously enabled panel running.
            topBarEnabled = data.topBarEnabled === true
            notificationFallbackEnabled = data.notificationFallbackEnabled === true
            notificationFallbackHistoryEnabled = data.notificationFallbackHistoryEnabled === true
            topBarVisibility = ["reserve", "autohide", "dodge-windows", "overlay"].indexOf(data.topBarVisibility) >= 0
                ? data.topBarVisibility : defaultProfile.topBarVisibility
            topBarOverMenu = data.topBarOverMenu === true
            topBarScreenMode = ["dock", "all", "selected"].indexOf(data.topBarScreenMode) >= 0
                ? data.topBarScreenMode : defaultProfile.topBarScreenMode
            topBarSelectedScreens = PunchiScreenSelection.normalizeSelection(
                data.topBarSelectedScreens)
            topBarDesktopMode = ["all", "selected"].indexOf(data.topBarDesktopMode) >= 0
                ? data.topBarDesktopMode : defaultProfile.topBarDesktopMode
            topBarSelectedDesktops = PunchiScreenSelection.normalizeSelection(
                data.topBarSelectedDesktops)
            topBarActivityMode = ["all", "selected"].indexOf(data.topBarActivityMode) >= 0
                ? data.topBarActivityMode : defaultProfile.topBarActivityMode
            topBarSelectedActivities = PunchiScreenSelection.normalizeSelection(
                data.topBarSelectedActivities)
            topBarOpacity = ["adaptive", "opaque", "translucent"].indexOf(data.topBarOpacity) >= 0
                ? data.topBarOpacity : defaultProfile.topBarOpacity
            topBarFloating = ["none", "applets", "panel"].indexOf(data.topBarFloating) >= 0
                ? data.topBarFloating : defaultProfile.topBarFloating
            topBarFloatingAttachOnContact = typeof data.topBarFloatingAttachOnContact === "boolean"
                ? data.topBarFloatingAttachOnContact : defaultProfile.topBarFloatingAttachOnContact
            topBarHeight = Number.isInteger(data.topBarHeight) && data.topBarHeight >= 36 && data.topBarHeight <= 96
                ? data.topBarHeight : defaultProfile.topBarHeight
            topBarIconSize = Number.isInteger(data.topBarIconSize) && data.topBarIconSize >= 16 && data.topBarIconSize <= 40
                ? data.topBarIconSize : defaultProfile.topBarIconSize
            topBarClockTimeFormat = PunchiClockPresets.validTimePreset(data.topBarClockTimeFormat)
                ? data.topBarClockTimeFormat : defaultProfile.topBarClockTimeFormat
            topBarClockDateFormat = PunchiClockPresets.validDatePreset(data.topBarClockDateFormat)
                ? data.topBarClockDateFormat : defaultProfile.topBarClockDateFormat
            topBarClockAlignment = ["center", "right"].indexOf(data.topBarClockAlignment) >= 0
                ? data.topBarClockAlignment : defaultProfile.topBarClockAlignment
            topBarClockPopupMode = ["balloon", "calendar"].indexOf(data.topBarClockPopupMode) >= 0
                ? data.topBarClockPopupMode : defaultProfile.topBarClockPopupMode
            topBarClockShowCpuPill = typeof data.topBarClockShowCpuPill === "boolean"
                ? data.topBarClockShowCpuPill : defaultProfile.topBarClockShowCpuPill
            topBarClockShowMediaPill = typeof data.topBarClockShowMediaPill === "boolean"
                ? data.topBarClockShowMediaPill : defaultProfile.topBarClockShowMediaPill
            topBarClockMediaSpectrumEnabled = typeof data.topBarClockMediaSpectrumEnabled === "boolean"
                ? data.topBarClockMediaSpectrumEnabled : defaultProfile.topBarClockMediaSpectrumEnabled
            topBarClockMediaSpectrumMulticolor = typeof data.topBarClockMediaSpectrumMulticolor === "boolean"
                ? data.topBarClockMediaSpectrumMulticolor : defaultProfile.topBarClockMediaSpectrumMulticolor
            topBarClockMediaArtworkStyle = ["rounded", "cassette", "cd"].indexOf(data.topBarClockMediaArtworkStyle) >= 0
                ? data.topBarClockMediaArtworkStyle : defaultProfile.topBarClockMediaArtworkStyle
            topBarClockMediaLayout = ["classic", "sideArtwork"].indexOf(data.topBarClockMediaLayout) >= 0
                ? data.topBarClockMediaLayout : defaultProfile.topBarClockMediaLayout
            topBarClockMediaEqualizerEnabled = typeof data.topBarClockMediaEqualizerEnabled === "boolean"
                ? data.topBarClockMediaEqualizerEnabled : defaultProfile.topBarClockMediaEqualizerEnabled
            topBarPerformanceAlerts = PerformanceAlerts.valid(data.topBarPerformanceAlerts)
                ? data.topBarPerformanceAlerts : ({})
            topBarMediaEqProfiles = PunchiAudioEqualizerPolicy.validProfilesMap(data.topBarMediaEqProfiles)
                ? PunchiAudioEqualizerPolicy.normalizeProfilesMap(data.topBarMediaEqProfiles) : ({})
            topBarMediaEqColorMode = PunchiAudioEqualizerPolicy.validColorMode(data.topBarMediaEqColorMode)
                ? data.topBarMediaEqColorMode : defaultProfile.topBarMediaEqColorMode
            topBarMediaEqCustomColor = PunchiAudioEqualizerPolicy.validHexColor(data.topBarMediaEqCustomColor)
                ? data.topBarMediaEqCustomColor.toLowerCase() : defaultProfile.topBarMediaEqCustomColor
            audioPrecautionsShown = data.audioPrecautionsShown === true
            audioWarningsEnabled = typeof data.audioWarningsEnabled === "boolean"
                ? data.audioWarningsEnabled : defaultProfile.audioWarningsEnabled
            topBarClockShowWeatherPill = typeof data.topBarClockShowWeatherPill === "boolean"
                ? data.topBarClockShowWeatherPill : defaultProfile.topBarClockShowWeatherPill
            topBarWeatherUnit = PunchiWeatherLocation.validUnit(data.topBarWeatherUnit)
                ? data.topBarWeatherUnit : defaultProfile.topBarWeatherUnit
            topBarWeatherLocation = PunchiWeatherLocation.validLocation(data.topBarWeatherLocation)
                ? PunchiWeatherLocation.normalizeLocation(data.topBarWeatherLocation)
                : PunchiWeatherLocation.defaultLocation()
            topBarShowBatteryPercentage = typeof data.topBarShowBatteryPercentage === "boolean"
                ? data.topBarShowBatteryPercentage : defaultProfile.topBarShowBatteryPercentage
            topBarBrightnessOsdVisible = typeof data.topBarBrightnessOsdVisible === "boolean"
                ? data.topBarBrightnessOsdVisible : defaultProfile.topBarBrightnessOsdVisible
            topBarCalendarHolidaysEnabled = typeof data.topBarCalendarHolidaysEnabled === "boolean"
                ? data.topBarCalendarHolidaysEnabled : defaultProfile.topBarCalendarHolidaysEnabled
            topBarCalendarHolidayRegion = typeof data.topBarCalendarHolidayRegion === "string"
                && data.topBarCalendarHolidayRegion.trim().length > 0
                && data.topBarCalendarHolidayRegion.length <= 32
                && !/[\u0000-\u001f\u007f\/\\]/.test(data.topBarCalendarHolidayRegion)
                && data.topBarCalendarHolidayRegion.indexOf("..") < 0
                ? data.topBarCalendarHolidayRegion : defaultProfile.topBarCalendarHolidayRegion
            topBarPowerProfileColorEnabled = typeof data.topBarPowerProfileColorEnabled === "boolean"
                ? data.topBarPowerProfileColorEnabled : defaultProfile.topBarPowerProfileColorEnabled
            topBarPowerSaverColor = PunchiPowerProfileColors.validColor(data.topBarPowerSaverColor)
                ? data.topBarPowerSaverColor : defaultProfile.topBarPowerSaverColor
            topBarBalancedColor = PunchiPowerProfileColors.validColor(data.topBarBalancedColor)
                ? data.topBarBalancedColor : defaultProfile.topBarBalancedColor
            topBarPerformanceColor = PunchiPowerProfileColors.validColor(data.topBarPerformanceColor)
                ? data.topBarPerformanceColor : defaultProfile.topBarPerformanceColor
            topBarThirdPartyTrayEnabled = typeof data.topBarThirdPartyTrayEnabled === "boolean"
                ? data.topBarThirdPartyTrayEnabled : defaultProfile.topBarThirdPartyTrayEnabled
            topBarTrayAutoHideEnabled = data.topBarTrayAutoHideEnabled === true
            topBarTrayRevealAnimation = PunchiTrayAutoHidePolicy.validRevealAnimation(
                data.topBarTrayRevealAnimation)
                ? data.topBarTrayRevealAnimation : defaultProfile.topBarTrayRevealAnimation
            topBarTrayItemModes = PunchiTrayItems.valid(data.topBarTrayItemModes)
                ? PunchiTrayItems.normalize(data.topBarTrayItemModes) : ({})
            const menuButtonIconMaximum = PunchiDefaultProfile.limits.menuButtonIconName.maximum
            const menuButtonTextMaximum = PunchiDefaultProfile.limits.menuButtonText.maximum
            topBarMenuButtonIcon = PunchiDockItemIds.validIconName(data.topBarMenuButtonIcon)
                && data.topBarMenuButtonIcon.length <= menuButtonIconMaximum
                ? data.topBarMenuButtonIcon : defaultProfile.topBarMenuButtonIcon
            topBarMenuButtonShowText = typeof data.topBarMenuButtonShowText === "boolean"
                ? data.topBarMenuButtonShowText : defaultProfile.topBarMenuButtonShowText
            topBarMenuButtonText = typeof data.topBarMenuButtonText === "string"
                && data.topBarMenuButtonText.length <= menuButtonTextMaximum
                && !/[\u0000-\u001f\u007f]/.test(data.topBarMenuButtonText)
                ? data.topBarMenuButtonText : defaultProfile.topBarMenuButtonText
            // A profile that stored only the numeric scale (the first control-
            // centre setting) is the previous contract: migrate it to Custom
            // with the same percentage, including 100 %. Profiles that name a
            // mode keep it; Custom is an explicit independent switch.
            const controlCenterRange = PunchiDefaultProfile.limits.controlCenterScale
            controlCenterKeepOpen = data.controlCenterKeepOpen === true
            controlCenterPinnedApps = PunchiControlCenterItems.validQuickApps(data.controlCenterPinnedApps)
                ? data.controlCenterPinnedApps.slice()
                : PunchiControlCenterItems.normalizeQuickApps(data.controlCenterPinnedApps)
            controlCenterLayout = PunchiControlCenterGeometry.validLayout(data.controlCenterLayout)
                ? data.controlCenterLayout : defaultProfile.controlCenterLayout
            panelItemModes = PunchiPanelItems.valid(data.panelItemModes)
                ? Object.assign({}, data.panelItemModes) : PunchiPanelItems.migrate(data.controlCenterItemModes)
            panelShowAll = typeof data.panelShowAll === "boolean"
                ? data.panelShowAll : data.controlCenterShowAll === true
            controlCenterItemModes = PunchiControlCenterItems.valid(data.controlCenterItemModes)
                ? Object.assign({}, data.controlCenterItemModes) : ({})
            controlCenterShowAll = data.controlCenterShowAll === true
            const hasControlCenterMode = data.controlCenterMode !== undefined
            const hasControlCenterCustom = typeof data.controlCenterCustom === "boolean"
            const validControlCenterScale = Number.isInteger(data.controlCenterScale)
                && data.controlCenterScale >= controlCenterRange.minimum
                && data.controlCenterScale <= controlCenterRange.maximum
            const legacyControlCenterScale = validControlCenterScale
                && !hasControlCenterMode && !hasControlCenterCustom
            controlCenterMode = hasControlCenterMode
                && PunchiControlCenterGeometry.validMode(data.controlCenterMode)
                ? data.controlCenterMode
                : legacyControlCenterScale ? "medium" : defaultProfile.controlCenterMode
            controlCenterCustom = hasControlCenterCustom ? data.controlCenterCustom
                : legacyControlCenterScale
            controlCenterScale = validControlCenterScale
                ? data.controlCenterScale : defaultProfile.controlCenterScale
            if (inRange(data.sizePercent, PunchiDefaultProfile.limits.sizePercent, true))
                sizePercent = data.sizePercent
            windowPreviewGeometry = PunchiWindowPreviewGeometry.validGeometry(
                data.windowPreviewGeometry)
                ? data.windowPreviewGeometry : defaultProfile.windowPreviewGeometry
            windowPreviewShowArrows = typeof data.windowPreviewShowArrows === "boolean"
                ? data.windowPreviewShowArrows : defaultProfile.windowPreviewShowArrows
            if (inRange(data.maximumIconScale, PunchiDefaultProfile.limits.maximumIconScale, false))
                maximumIconScale = data.maximumIconScale
            if (inRange(data.popupScale, PunchiDefaultProfile.limits.popupScale, false))
                popupScale = data.popupScale
            if (validPopupIconSize(data.popupIconSize, popupGridIconSizeMaximum))
                popupIconSize = data.popupIconSize
            if (validPopupIconSize(data.popupListIconSize, popupListIconSizeMaximum))
                popupListIconSize = data.popupListIconSize
            if (validPopupIconSize(data.popupFanIconSize, popupFanIconSizeMaximum))
                popupFanIconSize = data.popupFanIconSize
            if (inRange(data.popupFanRowLimit, popupFanRowLimits, true))
                popupFanRowLimit = data.popupFanRowLimit
            if (inRange(data.popupFanRowAngle, popupFanRowAngles, false))
                popupFanRowAngle = data.popupFanRowAngle
            if (inRange(data.popupFanSpeedPercent, popupFanSpeeds, true))
                popupFanSpeedPercent = data.popupFanSpeedPercent
            if (inRange(data.popupHeightPercent, PunchiDefaultProfile.limits.popupHeightPercent, true))
                popupHeightPercent = data.popupHeightPercent
            if (inRange(data.menuBackgroundOpacity,
                    PunchiDefaultProfile.limits.menuBackgroundOpacity, false))
                menuBackgroundOpacity = data.menuBackgroundOpacity
            if (inRange(data.menuIconScale, PunchiDefaultProfile.limits.menuIconScale, false))
                menuIconScale = data.menuIconScale
            if (["left", "right", "hidden"].indexOf(data.menuCloseButtonPosition) >= 0)
                menuCloseButtonPosition = data.menuCloseButtonPosition
            if (["normal", "compact"].indexOf(data.menuPresentation) >= 0)
                menuPresentation = data.menuPresentation
            if (typeof data.menuShortcut === "string" && data.menuShortcut.length <= 256
                    && !/[\u0000-\u001f\u007f]/.test(data.menuShortcut))
                menuShortcut = data.menuShortcut
            if (["none", "individual", "pulse", "bounce", "hop"].indexOf(data.menuHoverAnimation) >= 0)
                menuHoverAnimation = data.menuHoverAnimation
            if (["categories", "alphabetical", "manual"].indexOf(data.menuApplicationOrder) >= 0)
                menuApplicationOrder = data.menuApplicationOrder
            // Version 15 stored the paging arrows. The listing scrolls now, so
            // the same choice carries over to the scroll bar.
            if (typeof data.menuShowScrollBar === "boolean")
                menuShowScrollBar = data.menuShowScrollBar
            else if (typeof data.menuShowPageArrows === "boolean")
                menuShowScrollBar = data.menuShowPageArrows
            for (const key of ["magnificationEnabled", "reducedMotion", "bounceEnabled",
                    "recentApplicationsEnabled", "updateBadgeEnabled",
                    "menuBackgroundBlurEnabled", "menuShowDistributionName",
                    "menuShowSessionControls",
                    "menuShowLabels", "menuShowDock", "menuShowDockButton", "menuTextShadow",
                    "menuIgnoreShortcutInFullscreen"])
                if (typeof data[key] === "boolean") this[key] = data[key]
            if (["none", "slowBounce", "lateralRipple"].indexOf(data.windowMinimizeReaction) >= 0)
                windowMinimizeReaction = data.windowMinimizeReaction
            minimizeEffect = ["system", "none", "squash", "magiclamp"].indexOf(data.minimizeEffect) >= 0
                ? data.minimizeEffect : defaultProfile.minimizeEffect
            radialSwitcherSize = ["small", "normal", "large"].indexOf(data.radialSwitcherSize) >= 0
                ? data.radialSwitcherSize : defaultProfile.radialSwitcherSize
            radialSwitcherCapacity = [6, 8, 10].indexOf(data.radialSwitcherCapacity) >= 0
                ? data.radialSwitcherCapacity : defaultProfile.radialSwitcherCapacity
            radialSwitcherHoverAnimation = ["none", "individual", "pulse", "bounce", "radialHop"]
                    .indexOf(data.radialSwitcherHoverAnimation) >= 0
                ? data.radialSwitcherHoverAnimation : defaultProfile.radialSwitcherHoverAnimation
            for (const key of ["radialSwitcherShowAppName", "radialSwitcherShowTitle",
                    "radialSwitcherShowDots", "radialSwitcherAnimatePage",
                    "radialSwitcherAnimateCenter"])
                this[key] = typeof data[key] === "boolean" ? data[key] : defaultProfile[key]
            radialSwitcherRingMode = ["fixed", "rotating"].indexOf(data.radialSwitcherRingMode) >= 0
                ? data.radialSwitcherRingMode : defaultProfile.radialSwitcherRingMode
            if (inRange(data.recentApplicationsCount,
                    PunchiDefaultProfile.limits.recentApplicationsCount, true))
                recentApplicationsCount = data.recentApplicationsCount
            if (PunchiRecentPresentation.validPresentation(data.recentApplicationsPresentation))
                recentApplicationsPresentation = data.recentApplicationsPresentation
            if (PunchiRecentPresentation.validContainerLayout(data.recentApplicationsContainerLayout))
                recentApplicationsContainerLayout = data.recentApplicationsContainerLayout
            // An invalid map is dropped as a whole; partial trust would keep names
            // the picker cannot render.
            iconOverrides = PunchiDockItemIds.validIconOverrides(data.iconOverrides) ? data.iconOverrides : ({})
            if (PunchiDockItemIds.validList(data.pinnedIds)) {
                pinnedIds = data.pinnedIds.slice()
                if (data.version === 1 && pinnedIds.indexOf("item:trash") < 0
                        && pinnedIds.length < PunchiDockItemIds.maximumPins)
                    pinnedIds = pinnedIds.concat(["item:trash"])
                if (data.version < 3 && pinnedIds.indexOf("item:trash") >= 0
                        && pinnedIds.indexOf("item:downloads") < 0 && pinnedIds.length < PunchiDockItemIds.maximumPins) {
                    const migrated = pinnedIds.slice()
                    migrated.splice(migrated.indexOf("item:trash"), 0, "item:downloads")
                    pinnedIds = migrated
                }
            }
            applied = true
            return true
        } finally {
            bulkChange = false
            if (applied) profileApplied()
        }
    }
    function inRange(value, range, integer): bool {
        if (integer ? !Number.isInteger(value) : !Number.isFinite(value)) return false
        return value >= range.minimum && value <= range.maximum
    }
    function reset(): void {
        restore(PunchiDefaultProfile.fresh())
    }
}
