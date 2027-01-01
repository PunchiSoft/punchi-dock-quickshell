// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Canonical first-run profile. The dock reads this module when no stored
// profile exists, `Reset defaults` restores it, and the profile exchange
// exports the same document shape as data (never as executable JavaScript).
// Keep the keys aligned with PunchiShellSettings.snapshot().

const limits = {
    sizePercent: {minimum: 50, maximum: 150},
    maximumIconScale: {minimum: 1, maximum: 3},
    popupScale: {minimum: 0.8, maximum: 1.3},
    popupIconSize: {minimum: 24, maximum: 96},
    popupListIconSize: {minimum: 24, maximum: 64},
    popupFanIconSize: {minimum: 24, maximum: 56},
    popupFanRowLimit: {minimum: 3, maximum: 12},
    // Degrees each fan row leans past the previous one: negative to the left,
    // positive to the right, zero for a straight column.
    popupFanRowAngle: {minimum: -3, maximum: 3},
    popupFanSpeedPercent: {minimum: 50, maximum: 200},
    popupHeightPercent: {minimum: 40, maximum: 90},
    recentApplicationsCount: {minimum: 1, maximum: 20},
    // The menu keeps the original floor of 0.50, so the desktop never shows
    // through enough to make the grid unreadable.
    menuBackgroundOpacity: {minimum: 0.50, maximum: 1.0},
    menuIconScale: {minimum: 0.75, maximum: 1.5},
    controlCenterScale: {minimum: 75, maximum: 150},
    menuButtonText: {minimum: 0, maximum: 128},
    menuButtonIconName: {minimum: 0, maximum: 256}
}

// `desktopId` names the desktop entry an item launches. An empty one plus
// `defaultMimeTypes` names a role instead: the catalogue asks KDE which
// application this session prefers for those types, in this order, so a first
// run never pins a browser the distribution did not choose. The types are one
// space-separated string because a ListModel element stores an array as a
// nested model.
const launchers = [
    {appId: "files", desktopId: "org.kde.dolphin", title: qsTr("Files"), iconName: "system-file-manager"},
    {appId: "terminal", desktopId: "org.kde.konsole", title: qsTr("Terminal"), iconName: "utilities-terminal"},
    {appId: "browser", desktopId: "", title: qsTr("Browser"), iconName: "internet-web-browser",
        defaultMimeTypes: "x-scheme-handler/https x-scheme-handler/http text/html"},
    {appId: "kate", desktopId: "org.kde.kate", title: qsTr("Kate"), iconName: "kate"},
    {appId: "systemsettings", desktopId: "systemsettings", title: qsTr("System Settings"), iconName: "preferences-system"},
    {appId: "discover", desktopId: "org.kde.discover", title: qsTr("Discover"), iconName: "plasmadiscover"},
    {appId: "gwenview", desktopId: "org.kde.gwenview", title: qsTr("Gwenview"), iconName: "gwenview"},
    {appId: "okular", desktopId: "org.kde.okular", title: qsTr("Okular"), iconName: "okular"}
]

const profile = {
    version: 24,
    // Interface language: "auto" matches the desktop locale (normalizing
    // regional Spanish variants like es_CL/es_AR/es_MX to punchi_es.qm), "en"
    // forces English, or an explicit discovered catalog code such as "es".
    languageMode: "auto",
    downloadsView: "grid",
    dockEdge: "bottom",
    // Distance in logical pixels between the dock and its screen edge. It moves
    // the dock on the vertical axis at the bottom edge and on the horizontal
    // axis at the left and right edges.
    edgeMargin: 4,
    // A fresh profile reserves its space so the dock sits above an existing
    // Plasma panel; overlay and the other modes stay selectable.
    panelMode: "reserve",
    // One shared profile serves every screen. `selectedScreens` holds screen
    // connector names; the system primary is the fallback when none of them is
    // connected.
    screenMode: "all",
    selectedScreens: [],
    // Virtual desktops and KDE activities use their KWin identifiers, stored as
    // strings so a numeric desktop id round-trips.
    desktopMode: "all",
    selectedDesktops: [],
    activityMode: "all",
    selectedActivities: [],
    runningMarkersFollowDesktop: false,
    avoidInnerEdgeAutoHide: true,
    // The optional top panel. Off on a new install, in every profile written
    // before the field existed, and after Reset defaults.
    topBarEnabled: false,
    // Optional fallback org.freedesktop.Notifications server (top panel only).
    // Always off by default so Plasma or any third-party daemon keeps ownership.
    notificationFallbackEnabled: false,
    // Optional in-memory history for fallback-originated notifications only.
    notificationFallbackHistoryEnabled: false,
    // The panel keeps the established behaviour for profiles that predate
    // these fields: always visible, opaque and floating with its popups.
    topBarVisibility: "reserve",
    // Whether the top bar itself is painted above Punchi Menu. This is
    // deliberately independent from the bottom dock's menuShowDock policy.
    topBarOverMenu: false,
    // The panel follows the dock's screen set by default. Desktop and activity
    // filters are independent panel fields and default to all.
    topBarScreenMode: "dock",
    topBarSelectedScreens: [],
    topBarDesktopMode: "all",
    topBarSelectedDesktops: [],
    topBarActivityMode: "all",
    topBarSelectedActivities: [],
    topBarOpacity: "adaptive",
    topBarFloating: "panel",
    topBarFloatingAttachOnContact: true,
    // Logical panel measurements. The defaults reproduce the pre-setting
    // 48 px bar and 22 px small-medium icons; 100 % is the former controls card.
    topBarHeight: 48,
    topBarIconSize: 22,
    // Clock presentation. Both presets start on the regional format that the
    // panel used before the preference existed, so an old profile is unchanged.
    topBarClockTimeFormat: "system",
    topBarClockDateFormat: "system",
    // Clock well and popup presentation. Centered clock well and the segmented
    // Dashboard balloon are the defaults; `right` and `calendar` restore the
    // classic top-bar layout and standalone calendar popup.
    topBarClockAlignment: "center",
    topBarClockPopupMode: "balloon",
    topBarClockShowCpuPill: true,
    topBarClockShowMediaPill: true,
    topBarClockMediaSpectrumEnabled: true,
    topBarClockMediaSpectrumMulticolor: true,
    topBarClockMediaArtworkStyle: "rounded",
    // Visual layout for Dashboard -> Media ("classic" stacked default or "sideArtwork").
    topBarClockMediaLayout: "classic",
    // 6-band PipeWire playback equalizer section in Dashboard -> Media.
    // Shown by default (matching the audio spectrum), while audio processing
    // stays off until toggled on per output; profiles are keyed by node.name.
    topBarClockMediaEqualizerEnabled: true,
    topBarPerformanceAlerts: {},
    topBarMediaEqProfiles: {},
    topBarMediaEqColorMode: "gradient",
    topBarMediaEqCustomColor: "#3daee9",
    // Native Punchi audio popup warnings (first PunchiSound mode activation and
    // system volume > 100%). On by default for new and legacy profiles.
    audioWarningsEnabled: true,
    audioPrecautionsShown: false,
    topBarClockShowWeatherPill: false,
    topBarWeatherUnit: "system",
    topBarPowerProfileColorEnabled: true,
    topBarShowBatteryPercentage: false,
    topBarBrightnessOsdVisible: true,
    topBarCalendarHolidaysEnabled: true,
    topBarCalendarHolidayRegion: "auto",
    topBarPowerSaverColor: "blue",
    topBarBalancedColor: "normal",
    topBarPerformanceColor: "red",
    topBarWeatherLocation: {
        configured: false,
        name: "",
        admin1: "",
        country: "",
        displayName: "",
        latitude: 0,
        longitude: 0
    },
    // Passive SNI StatusNotifierHost strip for third-party tray apps (such as
    // Steam, Discord, or ChatGPT). Enabled by default while Plasma keeps
    // ownership of org.kde.StatusNotifierWatcher and its own tray.
    topBarThirdPartyTrayEnabled: true,
    topBarTrayItemModes: {},
    // Optional automatic hiding of non-pinned top-panel icons behind a
    // hover-revealed chevron. Always off by default.
    topBarTrayAutoHideEnabled: false,
    topBarTrayRevealAnimation: "elastic",
    // The Punchi menu trigger keeps its own icon and label. An empty text falls
    // back to Punchi; an unavailable icon preference falls back to the theme's
    // start-here-kde without rewriting the stored name.
    topBarMenuButtonIcon: "start-here-kde",
    topBarMenuButtonShowText: true,
    topBarMenuButtonText: "",
    // The control centre opens in Auto; Custom preserves the old numeric
    // percentage and only applies to the 21-unit base width.
    controlCenterLayout: "compact",
    controlCenterKeepOpen: false,
    controlCenterPinnedApps: [],
    panelItemModes: {},
    panelShowAll: false,
    controlCenterItemModes: {},
    controlCenterShowAll: false,
    controlCenterMode: "auto",
    controlCenterCustom: false,
    controlCenterScale: 100,
    sizePercent: 100,
    magnificationEnabled: true,
    // In-dock window preview shape. "both" grows width and height like the
    // prototype; "width" keeps the magnified icon height. Old profiles use the
    // default because the field is absent.
    windowPreviewGeometry: "both",
    windowPreviewShowArrows: true,
    reducedMotion: false,
    bounceEnabled: true,
    // The dock-side reaction to a window minimizing. Off by default; the
    // optional bounce or ripple is enabled in Settings -> General.
    windowMinimizeReaction: "none",
    // Optional KWin global minimize effect applied while Punchi runs and
    // restored on clean shutdown. "system" leaves KWin untouched.
    minimizeEffect: "system",
    // Visual preferences for the KWin-hosted Punchi Radial window switcher.
    // Activation and KWin TabBox ownership are never stored in portable profiles.
    radialSwitcherSize: "normal",
    radialSwitcherCapacity: 8,
    radialSwitcherHoverAnimation: "radialHop",
    radialSwitcherShowAppName: true,
    radialSwitcherShowTitle: true,
    radialSwitcherShowDots: true,
    radialSwitcherAnimatePage: true,
    radialSwitcherAnimateCenter: true,
    radialSwitcherRingMode: "fixed",
    maximumIconScale: 2.0,
    pinnedIds: ["files", "terminal", "item:folder:home", "browser", "kate",
        "systemsettings", "discover", "gwenview", "okular", "item:downloads",
        "item:trash"],
    iconOverrides: {},
    recentApplicationsEnabled: true,
    recentApplicationsCount: 5,
    // The applications open as one container item by default; the stored view
    // is a folder container view.
    recentApplicationsPresentation: "container",
    recentApplicationsContainerLayout: "list",
    updateBadgeEnabled: true,
    popupScale: 1.0,
    popupIconSize: 0,
    popupListIconSize: 0,
    popupFanIconSize: 0,
    popupFanRowLimit: 6,
    popupFanRowAngle: 1.3,
    popupFanSpeedPercent: 100,
    popupHeightPercent: 80,
    // Fullscreen menu presentation. The backdrop keeps the original floor of
    // 0.50 opacity, the distribution title is optional, the listing is
    // alphabetical by default and scrolls continuously (the Menu settings switch
    // it to category sections or the manual order), and the scroll bar starts
    // off so the surface keeps the reference's clean look; the Menu settings
    // turn it on for anyone who wants the navigation aid. The dock keeps its
    // place over the menu and the close button keeps the original corner
    // choice.
    menuBackgroundOpacity: 0.6,
    menuBackgroundBlurEnabled: true,
    menuShowDistributionName: true,
    // The header keeps the reference presentation. `compact` turns it into the
    // two-island stage (search circle plus the session capsule); a profile that
    // predates the field stays on `normal`.
    menuPresentation: "normal",
    // Show the Suspend/Restart/Shut Down/Log Out capsule in the compact menu
    // header by default. Users who already have the top panel can hide it so
    // the compact search circle sits centered on screen.
    menuShowSessionControls: true,
    menuApplicationOrder: "alphabetical",
    menuShowScrollBar: false,
    menuShowLabels: true,
    // The right-click menu renders sharp text by default: the text-colored
    // 0.56-opacity shadow doubles the glyph edge and reads as a blur at the
    // menu's 10 pt system font. The Menu switch turns the 0.25 shadow on only
    // there; the fullscreen menu, containers and Fan rows keep their own shadow.
    // A profile that already saved an explicit choice keeps it.
    menuTextShadow: false,
    // The fullscreen menu covers the dock by default, so the blurred backdrop
    // fills the screen. The Menu switch keeps the dock visible, magnified and
    // clickable over the backdrop; a profile that already saved a choice keeps it.
    menuShowDock: false,
    // The leading PunchiMenu button is part of the dock by default. The dock
    // context menu can remove it; this setting restores it.
    menuShowDockButton: true,
    menuIconScale: 1.0,
    menuCloseButtonPosition: "right",
    // Empty means no global shortcut is registered. The user opts in from
    // Settings -> Menu; the dock button remains available either way.
    menuShortcut: "",
    // Opt-in guard: ignore only the menu open shortcut when a fullscreen window
    // covers the target screen, without blocking Meta+<key> combinations.
    menuIgnoreShortcutInFullscreen: false,
    // The pointer jumps the glyph by default: the owner's jump profile (a
    // pointer-only impulse with squash and stretch), the same on every cell so
    // the surface stays calm. Settings -> Menu changes it, and a profile that
    // already saved a choice keeps it instead of following this default.
    menuHoverAnimation: "hop",
    containers: [
        {id: "downloads", path: "", title: qsTr("Downloads"), icon: "folder-downloads",
            layout: "grid", sortMode: "modified", browseSubfolders: true, memoryMode: "none",
            hiddenEntries: []},
        // Home lists the standard user folders as places to go, so the first-run
        // profile opens a selected folder in the file manager instead of
        // replacing the listing with its contents.
        {id: "home", path: "", title: qsTr("Home"), icon: "user-home", layout: "fan",
            sortMode: "name", browseSubfolders: false, memoryMode: "none", hiddenEntries: []}
    ]
}

// A fresh copy keeps a caller from changing the module for the next one.
function fresh() {
    return JSON.parse(JSON.stringify(profile))
}
