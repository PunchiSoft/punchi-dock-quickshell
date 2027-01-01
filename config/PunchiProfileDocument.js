// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

.import "PunchiDefaultProfile.js" as PunchiDefaultProfile
.import "PunchiControlCenterItems.js" as PunchiControlCenterItems
.import "PunchiPanelItems.js" as PunchiPanelItems
.import "PunchiTrayItems.js" as PunchiTrayItems
.import "PunchiTrayAutoHidePolicy.js" as PunchiTrayAutoHidePolicy
.import "PunchiPerformanceAlerts.js" as PerformanceAlerts
.import "PunchiAudioEqualizerPolicy.js" as PunchiAudioEqualizerPolicy
.import "PunchiClockPresets.js" as PunchiClockPresets
.import "PunchiControlCenterGeometry.js" as PunchiControlCenterGeometry
.import "PunchiDockItemIds.js" as PunchiDockItemIds
.import "PunchiPanelModes.js" as PunchiPanelModes
.import "PunchiPowerProfileColors.js" as PunchiPowerProfileColors
.import "PunchiRecentPresentation.js" as PunchiRecentPresentation
.import "PunchiScreenSelection.js" as PunchiScreenSelection
.import "PunchiWeatherLocation.js" as PunchiWeatherLocation
.import "PunchiWindowPreviewGeometry.js" as PunchiWindowPreviewGeometry

// Portable profile document exchanged with the user. It is data only: a
// profile never carries a command, a script or a path chosen by the file.
const schema = "punchi-dock-quickshell/profile"
const version = 1
// A complete profile stays small. The bound protects the shell from a
// multi-gigabyte read and keeps the preview parse a single bounded pass.
const maximumBytes = 262144

// String.length counts UTF-16 code units, but the native reader and writer
// bound the file in UTF-8 bytes. Count the encoded form so a multibyte profile
// cannot pass a guard the next start would reject.
function utf8ByteLength(text) {
    if (typeof text !== "string") return 0
    let bytes = 0
    for (let index = 0; index < text.length; ++index) {
        const code = text.codePointAt(index)
        if (code > 0xffff) {
            bytes += 4
            index += 1
        } else if (code >= 0x800) {
            bytes += 3
        } else if (code >= 0x80) {
            bytes += 2
        } else {
            bytes += 1
        }
    }
    return bytes
}

const booleanKeys = ["magnificationEnabled", "reducedMotion", "bounceEnabled",
    "recentApplicationsEnabled", "updateBadgeEnabled", "runningMarkersFollowDesktop",
    "avoidInnerEdgeAutoHide", "topBarEnabled", "notificationFallbackEnabled",
    "notificationFallbackHistoryEnabled", "topBarFloatingAttachOnContact", "controlCenterCustom",
    "topBarMenuButtonShowText", "topBarClockShowCpuPill", "topBarClockShowMediaPill",
    "topBarClockMediaSpectrumEnabled", "topBarClockMediaSpectrumMulticolor",
    "topBarClockMediaEqualizerEnabled", "audioWarningsEnabled", "audioPrecautionsShown",
    "topBarClockShowWeatherPill", "topBarPowerProfileColorEnabled", "topBarThirdPartyTrayEnabled",
    "topBarTrayAutoHideEnabled",
    "topBarShowBatteryPercentage", "topBarBrightnessOsdVisible",
    "topBarCalendarHolidaysEnabled",
    "menuBackgroundBlurEnabled",
    "menuShowDistributionName", "menuShowSessionControls",
    "menuShowScrollBar", "menuShowLabels", "menuShowDock", "menuShowDockButton",
    "menuTextShadow", "menuIgnoreShortcutInFullscreen",
    "radialSwitcherShowAppName", "radialSwitcherShowTitle",
    "radialSwitcherShowDots", "radialSwitcherAnimatePage",
    "radialSwitcherAnimateCenter",
    // Version 15 profiles stored the paging arrows under this key; it stays
    // accepted so an older export still migrates to the scroll bar.
    "menuShowPageArrows"]

function objectValue(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function own(object, key) {
    return Object.prototype.hasOwnProperty.call(object, key)
}

function unsafeKey(key) {
    return key === "__proto__" || key === "constructor" || key === "prototype"
}

function inRange(value, range, integer) {
    if (integer ? !Number.isInteger(value) : !Number.isFinite(value)) return false
    return value >= range.minimum && value <= range.maximum
}

function validOptionalIconSize(value, range) {
    return value === 0 || inRange(value, range, true)
}

function validShortcut(value) {
    if (typeof value !== "string" || value.length > 256) return false
    for (let index = 0; index < value.length; ++index) {
        const code = value.charCodeAt(index)
        if (code < 0x20 || code === 0x7f) return false
    }
    return true
}

function validLanguageMode(value) {
    if (typeof value !== "string") return false
    if (value === "auto" || value === "en") return true
    return /^[a-z]{2,3}(?:_[A-Z]{2})?$/.test(value)
}

function validate(profile) {
    if (!objectValue(profile)) return "not-profile"
    for (const key of Object.keys(profile))
        if (unsafeKey(key)) return "invalid-field"
    const profileVersion = profile.version
    if (!Number.isInteger(profileVersion) || profileVersion < 1) return "not-profile"
    if (profileVersion > PunchiDefaultProfile.profile.version) return "newer"
    if (own(profile, "languageMode") && !validLanguageMode(profile.languageMode))
        return "invalid-field"
    if (own(profile, "downloadsView") && !PunchiDockItemIds.validLayout(profile.downloadsView))
        return "invalid-field"
    if (own(profile, "containers") && !PunchiDockItemIds.validContainers(profile.containers))
        return "invalid-field"
    if (own(profile, "dockEdge") && ["bottom", "left", "right"].indexOf(profile.dockEdge) < 0)
        return "invalid-field"
    if (own(profile, "edgeMargin")
            && (!Number.isInteger(profile.edgeMargin)
                || profile.edgeMargin < 0 || profile.edgeMargin > 48))
        return "invalid-field"
    if (own(profile, "panelMode") && !PunchiPanelModes.accepts(profile.panelMode))
        return "invalid-field"
    if (own(profile, "screenMode") && !PunchiScreenSelection.acceptsMode(profile.screenMode))
        return "invalid-field"
    if (own(profile, "selectedScreens") && !PunchiScreenSelection.validSelection(profile.selectedScreens))
        return "invalid-field"
    if (own(profile, "desktopMode") && !PunchiScreenSelection.acceptsTargetMode(profile.desktopMode))
        return "invalid-field"
    if (own(profile, "selectedDesktops") && !PunchiScreenSelection.validSelection(profile.selectedDesktops))
        return "invalid-field"
    if (own(profile, "activityMode") && !PunchiScreenSelection.acceptsTargetMode(profile.activityMode))
        return "invalid-field"
    if (own(profile, "selectedActivities") && !PunchiScreenSelection.validSelection(profile.selectedActivities))
        return "invalid-field"
    if (own(profile, "sizePercent")
            && !inRange(profile.sizePercent, PunchiDefaultProfile.limits.sizePercent, true))
        return "invalid-field"
    if (own(profile, "windowPreviewGeometry")
            && !PunchiWindowPreviewGeometry.validGeometry(profile.windowPreviewGeometry))
        return "invalid-field"
    if (own(profile, "windowPreviewShowArrows") && typeof profile.windowPreviewShowArrows !== "boolean")
        return "invalid-field"
    if (own(profile, "maximumIconScale")
            && !inRange(profile.maximumIconScale, PunchiDefaultProfile.limits.maximumIconScale, false))
        return "invalid-field"
    if (own(profile, "popupScale")
            && !inRange(profile.popupScale, PunchiDefaultProfile.limits.popupScale, false))
        return "invalid-field"
    if (own(profile, "popupIconSize")
            && !validOptionalIconSize(profile.popupIconSize, PunchiDefaultProfile.limits.popupIconSize))
        return "invalid-field"
    if (own(profile, "popupListIconSize")
            && !validOptionalIconSize(profile.popupListIconSize, PunchiDefaultProfile.limits.popupListIconSize))
        return "invalid-field"
    if (own(profile, "popupFanIconSize")
            && !validOptionalIconSize(profile.popupFanIconSize, PunchiDefaultProfile.limits.popupFanIconSize))
        return "invalid-field"
    if (own(profile, "popupFanRowLimit")
            && !inRange(profile.popupFanRowLimit, PunchiDefaultProfile.limits.popupFanRowLimit, true))
        return "invalid-field"
    if (own(profile, "popupFanRowAngle")
            && !inRange(profile.popupFanRowAngle, PunchiDefaultProfile.limits.popupFanRowAngle, false))
        return "invalid-field"
    if (own(profile, "popupFanSpeedPercent")
            && !inRange(profile.popupFanSpeedPercent, PunchiDefaultProfile.limits.popupFanSpeedPercent, true))
        return "invalid-field"
    if (own(profile, "popupHeightPercent")
            && !inRange(profile.popupHeightPercent, PunchiDefaultProfile.limits.popupHeightPercent, true))
        return "invalid-field"
    if (own(profile, "menuBackgroundOpacity")
            && !inRange(profile.menuBackgroundOpacity,
                PunchiDefaultProfile.limits.menuBackgroundOpacity, false))
        return "invalid-field"
    if (own(profile, "menuIconScale")
            && !inRange(profile.menuIconScale, PunchiDefaultProfile.limits.menuIconScale, false))
        return "invalid-field"
    if (own(profile, "topBarScreenMode")
            && ["dock", "all", "selected"].indexOf(profile.topBarScreenMode) < 0)
        return "invalid-field"
    if (own(profile, "topBarSelectedScreens")
            && !PunchiScreenSelection.validSelection(profile.topBarSelectedScreens))
        return "invalid-field"
    if (own(profile, "topBarDesktopMode")
            && !PunchiScreenSelection.acceptsTargetMode(profile.topBarDesktopMode))
        return "invalid-field"
    if (own(profile, "topBarSelectedDesktops")
            && !PunchiScreenSelection.validSelection(profile.topBarSelectedDesktops))
        return "invalid-field"
    if (own(profile, "topBarActivityMode")
            && !PunchiScreenSelection.acceptsTargetMode(profile.topBarActivityMode))
        return "invalid-field"
    if (own(profile, "topBarSelectedActivities")
            && !PunchiScreenSelection.validSelection(profile.topBarSelectedActivities))
        return "invalid-field"
    if (own(profile, "topBarOverMenu") && typeof profile.topBarOverMenu !== "boolean")
        return "invalid-field"
    if (own(profile, "topBarHeight") && !inRange(profile.topBarHeight,
            {minimum: 36, maximum: 96}, true)) return "invalid-field"
    if (own(profile, "topBarIconSize") && !inRange(profile.topBarIconSize,
            {minimum: 16, maximum: 40}, true)) return "invalid-field"
    if (own(profile, "topBarClockTimeFormat")
            && !PunchiClockPresets.validTimePreset(profile.topBarClockTimeFormat))
        return "invalid-field"
    if (own(profile, "topBarClockDateFormat")
            && !PunchiClockPresets.validDatePreset(profile.topBarClockDateFormat))
        return "invalid-field"
    if (own(profile, "topBarClockAlignment")
            && ["center", "right"].indexOf(profile.topBarClockAlignment) < 0)
        return "invalid-field"
    if (own(profile, "topBarClockPopupMode")
            && ["balloon", "calendar"].indexOf(profile.topBarClockPopupMode) < 0)
        return "invalid-field"
    if (own(profile, "topBarClockMediaArtworkStyle")
            && ["rounded", "cassette", "cd"].indexOf(profile.topBarClockMediaArtworkStyle) < 0)
        return "invalid-field"
    if (own(profile, "topBarClockMediaLayout")
            && ["classic", "sideArtwork"].indexOf(profile.topBarClockMediaLayout) < 0)
        return "invalid-field"
    if (own(profile, "topBarPerformanceAlerts") && !PerformanceAlerts.valid(profile.topBarPerformanceAlerts))
        return "invalid-field"
    if (own(profile, "topBarMediaEqProfiles")
            && !PunchiAudioEqualizerPolicy.validProfilesMap(profile.topBarMediaEqProfiles))
        return "invalid-field"
    if (own(profile, "topBarMediaEqColorMode")
            && !PunchiAudioEqualizerPolicy.validColorMode(profile.topBarMediaEqColorMode))
        return "invalid-field"
    if (own(profile, "topBarMediaEqCustomColor")
            && !PunchiAudioEqualizerPolicy.validHexColor(profile.topBarMediaEqCustomColor))
        return "invalid-field"
    if (own(profile, "topBarWeatherUnit")
            && !PunchiWeatherLocation.validUnit(profile.topBarWeatherUnit))
        return "invalid-field"
    if (own(profile, "topBarCalendarHolidayRegion")
            && (typeof profile.topBarCalendarHolidayRegion !== "string"
                || profile.topBarCalendarHolidayRegion.trim().length === 0
                || profile.topBarCalendarHolidayRegion.length > 32
                || /[\u0000-\u001f\u007f\/\\]/.test(profile.topBarCalendarHolidayRegion)
                || profile.topBarCalendarHolidayRegion.indexOf("..") >= 0))
        return "invalid-field"
    if (own(profile, "topBarWeatherLocation")
            && !PunchiWeatherLocation.validLocation(profile.topBarWeatherLocation))
        return "invalid-field"
    if (own(profile, "topBarPowerSaverColor")
            && !PunchiPowerProfileColors.validColor(profile.topBarPowerSaverColor))
        return "invalid-field"
    if (own(profile, "topBarBalancedColor")
            && !PunchiPowerProfileColors.validColor(profile.topBarBalancedColor))
        return "invalid-field"
    if (own(profile, "topBarPerformanceColor")
            && !PunchiPowerProfileColors.validColor(profile.topBarPerformanceColor))
        return "invalid-field"
    if (own(profile, "topBarMenuButtonIcon")
            && (!PunchiDockItemIds.validIconName(profile.topBarMenuButtonIcon)
                || profile.topBarMenuButtonIcon.length
                    > PunchiDefaultProfile.limits.menuButtonIconName.maximum))
        return "invalid-field"
    if (own(profile, "topBarMenuButtonText")
            && (typeof profile.topBarMenuButtonText !== "string"
                || profile.topBarMenuButtonText.length
                    > PunchiDefaultProfile.limits.menuButtonText.maximum
                || /[\u0000-\u001f\u007f]/.test(profile.topBarMenuButtonText)))
        return "invalid-field"
    if (own(profile, "controlCenterKeepOpen")
            && typeof profile.controlCenterKeepOpen !== "boolean") return "invalid-field"
    if (own(profile, "controlCenterPinnedApps")
            && !PunchiControlCenterItems.validQuickApps(profile.controlCenterPinnedApps))
        return "invalid-field"
    if (own(profile, "controlCenterLayout")
            && !PunchiControlCenterGeometry.validLayout(profile.controlCenterLayout)) return "invalid-field"
    if (own(profile, "topBarTrayItemModes") && !PunchiTrayItems.valid(profile.topBarTrayItemModes))
        return "invalid-field"
    if (own(profile, "topBarTrayRevealAnimation")
            && !PunchiTrayAutoHidePolicy.validRevealAnimation(profile.topBarTrayRevealAnimation))
        return "invalid-field"
    if (own(profile, "panelItemModes") && !PunchiPanelItems.valid(profile.panelItemModes)) return "invalid-field"
    if (own(profile, "panelShowAll") && typeof profile.panelShowAll !== "boolean") return "invalid-field"
    if (own(profile, "controlCenterItemModes")
            && !PunchiControlCenterItems.valid(profile.controlCenterItemModes)) return "invalid-field"
    if (own(profile, "controlCenterShowAll")
            && typeof profile.controlCenterShowAll !== "boolean") return "invalid-field"
    if (own(profile, "controlCenterMode")
            && !PunchiControlCenterGeometry.validMode(profile.controlCenterMode))
        return "invalid-field"
    if (own(profile, "controlCenterScale")
            && !inRange(profile.controlCenterScale,
                PunchiDefaultProfile.limits.controlCenterScale, true))
        return "invalid-field"
    if (own(profile, "topBarVisibility")
            && ["reserve", "autohide", "dodge-windows", "overlay"].indexOf(profile.topBarVisibility) < 0)
        return "invalid-field"
    if (own(profile, "topBarOpacity")
            && ["adaptive", "opaque", "translucent"].indexOf(profile.topBarOpacity) < 0)
        return "invalid-field"
    if (own(profile, "topBarFloating")
            && ["none", "applets", "panel"].indexOf(profile.topBarFloating) < 0)
        return "invalid-field"
    if (own(profile, "menuCloseButtonPosition")
            && ["left", "right", "hidden"].indexOf(profile.menuCloseButtonPosition) < 0)
        return "invalid-field"
    if (own(profile, "menuPresentation")
            && ["normal", "compact"].indexOf(profile.menuPresentation) < 0)
        return "invalid-field"
    if (own(profile, "menuShortcut") && !validShortcut(profile.menuShortcut))
        return "invalid-field"
    if (own(profile, "menuHoverAnimation")
            && ["none", "individual", "pulse", "bounce", "hop"].indexOf(profile.menuHoverAnimation) < 0)
        return "invalid-field"
    if (own(profile, "windowMinimizeReaction")
            && ["none", "slowBounce", "lateralRipple"].indexOf(profile.windowMinimizeReaction) < 0)
        return "invalid-field"
    if (own(profile, "minimizeEffect")
            && ["system", "none", "squash", "magiclamp"].indexOf(profile.minimizeEffect) < 0)
        return "invalid-field"
    if (own(profile, "radialSwitcherSize")
            && ["small", "normal", "large"].indexOf(profile.radialSwitcherSize) < 0)
        return "invalid-field"
    if (own(profile, "radialSwitcherCapacity")
            && [6, 8, 10].indexOf(profile.radialSwitcherCapacity) < 0)
        return "invalid-field"
    if (own(profile, "radialSwitcherHoverAnimation")
            && ["none", "individual", "pulse", "bounce", "radialHop"].indexOf(profile.radialSwitcherHoverAnimation) < 0)
        return "invalid-field"
    if (own(profile, "radialSwitcherRingMode")
            && ["fixed", "rotating"].indexOf(profile.radialSwitcherRingMode) < 0)
        return "invalid-field"
    if (own(profile, "menuApplicationOrder")
            && ["categories", "alphabetical", "manual"].indexOf(profile.menuApplicationOrder) < 0)
        return "invalid-field"
    if (own(profile, "recentApplicationsCount")
            && !inRange(profile.recentApplicationsCount,
                PunchiDefaultProfile.limits.recentApplicationsCount, true))
        return "invalid-field"
    if (own(profile, "recentApplicationsPresentation")
            && !PunchiRecentPresentation.validPresentation(profile.recentApplicationsPresentation))
        return "invalid-field"
    if (own(profile, "recentApplicationsContainerLayout")
            && !PunchiRecentPresentation.validContainerLayout(profile.recentApplicationsContainerLayout))
        return "invalid-field"
    for (const key of booleanKeys)
        if (own(profile, key) && typeof profile[key] !== "boolean") return "invalid-field"
    if (own(profile, "iconOverrides") && !PunchiDockItemIds.validIconOverrides(profile.iconOverrides))
        return "invalid-field"
    if (own(profile, "pinnedIds") && !PunchiDockItemIds.validList(profile.pinnedIds))
        return "invalid-field"
    return ""
}

// The exported document is self-describing, so a future file that this build
// cannot read is rejected before any value reaches the settings object.
function serialize(profile) {
    try {
        return JSON.stringify({schema: schema, version: version, profile: profile}, null, 2) + "\n"
    } catch (error) {
        return ""
    }
}

// Accepts the portable document and the raw saved profile, so a user can copy
// the settings file itself. Both paths pass the same field validation.
function parse(text) {
    if (typeof text !== "string" || text.length === 0) return {ok: false, reason: "invalid-json"}
    if (text.length > maximumBytes) return {ok: false, reason: "too-large"}
    let document
    try {
        document = JSON.parse(text)
    } catch (error) {
        return {ok: false, reason: "invalid-json"}
    }
    if (!objectValue(document)) return {ok: false, reason: "not-profile"}
    let profile = document
    if (own(document, "schema")) {
        if (document.schema !== schema) return {ok: false, reason: "not-profile"}
        if (!Number.isInteger(document.version) || document.version < 1)
            return {ok: false, reason: "not-profile"}
        if (document.version > version) return {ok: false, reason: "newer"}
        if (!objectValue(document.profile)) return {ok: false, reason: "not-profile"}
        profile = document.profile
    }
    const reason = validate(profile)
    return reason.length > 0 ? {ok: false, reason: reason} : {ok: true, profile: profile}
}
