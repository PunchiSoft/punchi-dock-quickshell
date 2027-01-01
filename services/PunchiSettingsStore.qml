// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import Quickshell
import Punchi.Kde as Native
import "../config"
import "../config/PunchiDefaultProfile.js" as PunchiDefaultProfile
import "../config/PunchiPanelModes.js" as PunchiPanelModes
import "../config/PunchiProfileDocument.js" as PunchiProfileDocument
import "PunchiNativeLists.js" as PunchiNativeLists
// Scope (a non-visual ReloadPropagator) instead of QtObject: the persistent
// session must be a real child. A PersistentProperties held as a property value
// is not matched by Quickshell's reloader, so its `loaded` signal fires with no
// restored state and re-applying the start mode after every reload clobbers live
// changes. `Singleton` also groups children but Qt rejects it outside its own
// root component.
Scope {
    id: root
    required property PunchiShellSettings settings
    property bool ready: false
    // A profile written by a newer build or one that could not be read or
    // parsed is kept untouched instead of being replaced by this build's
    // defaults on the next save or across Quickshell reloads.
    property bool writeBlocked: false
    property string blockReason: ""
    readonly property string configHome: {
        const configured = Quickshell.env("XDG_CONFIG_HOME")
        return configured && configured.charAt(0) === "/"
            ? configured : Quickshell.env("HOME") + "/.config"
    }
    // A trial run exports an absolute profile directory so it never reads or
    // writes the profile an installed copy owns.
    readonly property string profileDir: {
        const dir = Quickshell.env("PUNCHI_PROFILE_DIR")
        return dir && dir.charAt(0) === "/" ? dir : ""
    }
    readonly property string path: profileDir.length > 0
        ? profileDir + "/punchi-dock-quickshell.json"
        : configHome + "/punchi-dock-quickshell.json"
    readonly property string legacyPath: profileDir.length > 0
        ? profileDir + "/punchi-shell.json"
        : configHome + "/punchi-shell.json"
    // The owned settings file goes through the same bounded, regular-file-only,
    // atomic 0600 reader/writer as imported and exported profiles.
    readonly property var reader: Native.ProfileFile {}
    readonly property string translationsDir: {
        const overrideDir = Quickshell.env("PUNCHI_TRANSLATIONS_DIR")
        return overrideDir && overrideDir.length > 0
            ? overrideDir
            : Qt.resolvedUrl("../translations").toString()
    }
    readonly property var translator: Native.TranslationController {
        translationsDir: root.translationsDir
        languageMode: root.settings.languageMode
        onAvailableLanguagesChanged: root.settings.availableLanguages
            = PunchiNativeLists.toArray(availableLanguages)
        onActiveLanguageChanged: root.settings.activeLanguage = activeLanguage
        Component.onCompleted: {
            root.settings.availableLanguages = PunchiNativeLists.toArray(availableLanguages)
            root.settings.activeLanguage = activeLanguage
        }
    }
    PersistentProperties {
        id: sessionState
        reloadableId: "punchi-shell-settings"
        property string snapshot: ""
        property bool writeBlocked: false
        property string blockReason: ""
        onLoaded: root.initialize(sessionState.snapshot,
            sessionState.writeBlocked, sessionState.blockReason)
    }
    function writeStored(text: string): bool {
        const result = reader.writePath(root.path, text, PunchiProfileDocument.maximumBytes)
        if (result && result.ok) return true
        console.warn("Punchi Dock Quickshell: settings save failed")
        return false
    }
    function save(): void {
        if (!ready || writeBlocked || settings.bulkChange) return
        const snapshot = JSON.stringify(settings.snapshot(), null, 2)
        // Never replace a readable profile with one the bounded loader would
        // reject on the next start. The previous file stays intact.
        if (PunchiProfileDocument.utf8ByteLength(snapshot)
                > PunchiProfileDocument.maximumBytes) {
            console.warn("Punchi Dock Quickshell: settings profile exceeds the storage limit")
            return
        }
        sessionState.snapshot = snapshot
        writeStored(snapshot)
    }
    readonly property Connections changes: Connections {
        target: root.settings
        function onLanguageModeChanged() { root.save() }
        function onDownloadsViewChanged() { root.save() }
        function onDockEdgeChanged() { root.save() }
        function onEdgeMarginChanged() { root.save() }
        function onPanelModeChanged() { root.save() }
        function onScreenModeChanged() { root.save() }
        function onSelectedScreensChanged() { root.save() }
        function onDesktopModeChanged() { root.save() }
        function onSelectedDesktopsChanged() { root.save() }
        function onActivityModeChanged() { root.save() }
        function onSelectedActivitiesChanged() { root.save() }
        function onRunningMarkersFollowDesktopChanged() { root.save() }
        function onAvoidInnerEdgeAutoHideChanged() { root.save() }
        function onTopBarEnabledChanged() { root.save() }
        function onTopBarVisibilityChanged() { root.save() }
        function onTopBarOverMenuChanged() { root.save() }
        function onTopBarScreenModeChanged() { root.save() }
        function onTopBarSelectedScreensChanged() { root.save() }
        function onTopBarDesktopModeChanged() { root.save() }
        function onTopBarSelectedDesktopsChanged() { root.save() }
        function onTopBarActivityModeChanged() { root.save() }
        function onTopBarSelectedActivitiesChanged() { root.save() }
        function onTopBarOpacityChanged() { root.save() }
        function onTopBarFloatingChanged() { root.save() }
        function onTopBarFloatingAttachOnContactChanged() { root.save() }
        function onTopBarHeightChanged() { root.save() }
        function onTopBarIconSizeChanged() { root.save() }
        function onTopBarClockTimeFormatChanged() { root.save() }
        function onTopBarClockDateFormatChanged() { root.save() }
        function onTopBarClockAlignmentChanged() { root.save() }
        function onTopBarClockPopupModeChanged() { root.save() }
        function onTopBarClockShowCpuPillChanged() { root.save() }
        function onTopBarClockShowMediaPillChanged() { root.save() }
        function onTopBarClockMediaSpectrumEnabledChanged() { root.save() }
        function onTopBarClockMediaSpectrumMulticolorChanged() { root.save() }
        function onTopBarClockMediaArtworkStyleChanged() { root.save() }
        function onTopBarClockMediaLayoutChanged() { root.save() }
        function onTopBarClockMediaEqualizerEnabledChanged() { root.save() }
        function onTopBarPerformanceAlertsChanged() { root.save() }
        function onTopBarMediaEqProfilesChanged() { root.save() }
        function onTopBarMediaEqColorModeChanged() { root.save() }
        function onTopBarMediaEqCustomColorChanged() { root.save() }
        function onAudioPrecautionsShownChanged() { root.save() }
        function onAudioWarningsEnabledChanged() { root.save() }
        function onTopBarClockShowWeatherPillChanged() { root.save() }
        function onTopBarPowerProfileColorEnabledChanged() { root.save() }
        function onTopBarPowerSaverColorChanged() { root.save() }
        function onTopBarBalancedColorChanged() { root.save() }
        function onTopBarPerformanceColorChanged() { root.save() }
        function onTopBarThirdPartyTrayEnabledChanged() { root.save() }
        function onTopBarTrayAutoHideEnabledChanged() { root.save() }
        function onTopBarTrayRevealAnimationChanged() { root.save() }
        function onTopBarMenuButtonIconChanged() { root.save() }
        function onTopBarMenuButtonShowTextChanged() { root.save() }
        function onTopBarMenuButtonTextChanged() { root.save() }
        function onControlCenterKeepOpenChanged() { root.save() }
        function onControlCenterPinnedAppsChanged() { root.save() }
        function onControlCenterLayoutChanged() { root.save() }
        function onNotificationFallbackEnabledChanged() { root.save() }
        function onNotificationFallbackHistoryEnabledChanged() { root.save() }
        function onPanelItemModesChanged() { root.save() }
        function onTopBarTrayItemModesChanged() { root.save() }
        function onPanelShowAllChanged() { root.save() }
        function onControlCenterItemModesChanged() { root.save() }
        function onControlCenterShowAllChanged() { root.save() }
        function onControlCenterModeChanged() { root.save() }
        function onControlCenterCustomChanged() { root.save() }
        function onControlCenterScaleChanged() { root.save() }
        function onTopBarShowBatteryPercentageChanged() { root.save() }
        function onTopBarBrightnessOsdVisibleChanged() { root.save() }
        function onTopBarCalendarHolidaysEnabledChanged() { root.save() }
        function onTopBarCalendarHolidayRegionChanged() { root.save() }
        function onTopBarWeatherUnitChanged() { root.save() }
        function onTopBarWeatherLocationChanged() { root.save() }
        function onSizePercentChanged() { root.save() }
        function onMaximumIconScaleChanged() { root.save() }
        function onMagnificationEnabledChanged() { root.save() }
        function onWindowPreviewGeometryChanged() { root.save() }
        function onWindowPreviewShowArrowsChanged() { root.save() }
        function onReducedMotionChanged() { root.save() }
        function onBounceEnabledChanged() { root.save() }
        function onRecentApplicationsEnabledChanged() { root.save() }
        function onRecentApplicationsCountChanged() { root.save() }
        function onRecentApplicationsPresentationChanged() { root.save() }
        function onRecentApplicationsContainerLayoutChanged() { root.save() }
        function onUpdateBadgeEnabledChanged() { root.save() }
        function onPinnedIdsChanged() { root.save() }
        function onIconOverridesChanged() { root.save() }
        function onContainersChanged() { root.save() }
        function onPopupScaleChanged() { root.save() }
        function onPopupIconSizeChanged() { root.save() }
        function onPopupHeightPercentChanged() { root.save() }
        function onPopupListIconSizeChanged() { root.save() }
        function onPopupFanIconSizeChanged() { root.save() }
        function onPopupFanRowLimitChanged() { root.save() }
        function onPopupFanRowAngleChanged() { root.save() }
        function onPopupFanSpeedPercentChanged() { root.save() }
        function onWindowMinimizeReactionChanged() { root.save() }
        function onMinimizeEffectChanged() { root.save() }
        function onRadialSwitcherSizeChanged() { root.save() }
        function onRadialSwitcherCapacityChanged() { root.save() }
        function onRadialSwitcherHoverAnimationChanged() { root.save() }
        function onRadialSwitcherShowAppNameChanged() { root.save() }
        function onRadialSwitcherShowTitleChanged() { root.save() }
        function onRadialSwitcherShowDotsChanged() { root.save() }
        function onRadialSwitcherAnimatePageChanged() { root.save() }
        function onRadialSwitcherAnimateCenterChanged() { root.save() }
        function onRadialSwitcherRingModeChanged() { root.save() }
        // The menu options live in their own settings category; without these
        // handlers a change reached the open menu and was never written back.
        function onMenuBackgroundOpacityChanged() { root.save() }
        function onMenuBackgroundBlurEnabledChanged() { root.save() }
        function onMenuShowDistributionNameChanged() { root.save() }
        function onMenuShowSessionControlsChanged() { root.save() }
        function onMenuPresentationChanged() { root.save() }
        function onMenuApplicationOrderChanged() { root.save() }
        function onMenuShowScrollBarChanged() { root.save() }
        function onMenuShowLabelsChanged() { root.save() }
        function onMenuTextShadowChanged() { root.save() }
        function onMenuShowDockChanged() { root.save() }
        function onMenuShowDockButtonChanged() { root.save() }
        function onMenuIconScaleChanged() { root.save() }
        function onMenuCloseButtonPositionChanged() { root.save() }
        function onMenuShortcutChanged() { root.save() }
        function onMenuIgnoreShortcutInFullscreenChanged() { root.save() }
        function onMenuHoverAnimationChanged() { root.save() }
        function onProfileApplied() { root.save() }
    }
    function readStored(path: string): var {
        const result = reader.readPath(path, PunchiProfileDocument.maximumBytes)
        if (result && result.ok) return {ok: true, text: result.text, error: ""}
        const error = result && result.error ? result.error : "read-failed"
        // A missing file is the normal first start; every other outcome keeps
        // the defaults and must not fall back to the legacy profile.
        if (error !== "missing")
            console.warn("Punchi Dock Quickshell: settings read failed:", error)
        return {ok: false, text: "", error: error}
    }
    function initialize(previous: string, previousWriteBlocked: bool, previousBlockReason: string): void {
        ready = false
        writeBlocked = false
        blockReason = ""
        let text = previousWriteBlocked ? "" : previous
        let migrateLegacy = false
        let migrateControlCenter = false
        let readBlocked = false
        let nextReason = ""
        if (text.length === 0) {
            const current = readStored(root.path)
            if (current.ok) {
                text = current.text
                if (text.length === 0) {
                    const legacy = readStored(root.legacyPath)
                    if (legacy.ok && legacy.text.length > 0) {
                        text = legacy.text
                        migrateLegacy = true
                    } else {
                        readBlocked = true
                        nextReason = "empty"
                        console.warn("Punchi Dock Quickshell: empty settings file; keeping it and using defaults")
                    }
                }
            } else if (current.error === "missing") {
                const legacy = readStored(root.legacyPath)
                if (legacy.ok && legacy.text.length > 0) {
                    text = legacy.text
                    migrateLegacy = true
                }
            } else {
                readBlocked = true
                nextReason = current.error
            }
        }
        if (readBlocked) {
            writeBlocked = true
            blockReason = nextReason
            settings.reset()
        } else if (text.length === 0) {
            settings.reset()
        } else if (PunchiProfileDocument.utf8ByteLength(text)
                > PunchiProfileDocument.maximumBytes) {
            writeBlocked = true
            blockReason = "too-large"
            settings.reset()
            console.warn("Punchi Dock Quickshell: settings profile exceeds the storage limit; keeping it and using defaults")
        } else {
            try {
                const parsed = JSON.parse(text)
                const parsedVersion = parsed && Number.isInteger(parsed.version)
                    ? parsed.version : 0
                if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
                    writeBlocked = true
                    blockReason = "invalid-json"
                    settings.reset()
                    console.warn("Punchi Dock Quickshell: invalid settings JSON; keeping file and using defaults")
                } else if (parsedVersion > PunchiDefaultProfile.profile.version) {
                    // Downgrade: this build cannot read the newer shape. Keep
                    // the file and block writes so defaults never replace it.
                    writeBlocked = true
                    blockReason = "newer-version"
                    settings.reset()
                    console.warn("Punchi Dock Quickshell: settings profile is newer than this build; keeping it and using defaults")
                } else {
                    const restored = settings.restore(parsed)
                    if (!restored) {
                        // A profile this build cannot apply is still the user's
                        // file: keep it instead of replacing it with defaults.
                        writeBlocked = true
                        blockReason = "unrestorable"
                        settings.reset()
                        console.warn("Punchi Dock Quickshell: settings profile could not be read; keeping it and using defaults")
                    } else {
                        if (migrateLegacy) writeStored(text)
                        // A profile that stored only the numeric control-centre
                        // scale is rewritten with its migrated Custom profile, so
                        // the next start reads the current shape instead of
                        // re-migrating it.
                        const range = PunchiDefaultProfile.limits.controlCenterScale
                        migrateControlCenter = parsed.controlCenterScale !== undefined
                            && Number.isInteger(parsed.controlCenterScale)
                            && parsed.controlCenterScale >= range.minimum
                            && parsed.controlCenterScale <= range.maximum
                            && parsed.controlCenterMode === undefined
                            && parsed.controlCenterCustom === undefined
                    }
                }
            } catch (error) {
                writeBlocked = true
                blockReason = "invalid-json"
                settings.reset()
                console.warn("Punchi Dock Quickshell: invalid settings JSON; keeping file and using defaults")
            }
        }
        // Startup overrides apply once, not on each source reload. The session
        // object is now a real child, so it is restored before this signal.
        if (previous.length === 0 && !previousWriteBlocked) {
            const mode = Quickshell.env("PUNCHI_DOCK_MODE")
            if (PunchiPanelModes.accepts(mode))
                settings.panelMode = PunchiPanelModes.normalize(mode)
        }
        sessionState.writeBlocked = writeBlocked
        sessionState.blockReason = blockReason
        sessionState.snapshot = writeBlocked ? "" : JSON.stringify(settings.snapshot(), null, 2)
        ready = true
        if (migrateControlCenter && !writeBlocked) save()
    }
}
