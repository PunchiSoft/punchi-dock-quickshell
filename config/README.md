# Config

PunchiDockMetrics derives shared geometry from Kirigami.Units. PunchiShellSettings exposes
reactive preferences; PunchiTooltipStyle owns balloon metrics. PunchiMotionPreferences supplies
KDE animation durations, and `PunchiMotion.js` owns the shared cubic-bezier tokens (`enter`,
`exit`, `move`, `drawer`) that the menu, the popup family and auto-hide bind through
`Easing.BezierSpline`. PunchiDockMetrics also sizes the update badge (`badgeBaseSize`,
`badgeFontPixelSize`, `badgeInset`), taken from `Kirigami.Units.iconSizes.small`,
`Kirigami.Theme.smallFont` and `Kirigami.Units.smallSpacing`. PunchiUpdateBadge lays
them out at the configured maximum magnification on the icon corner.

`PunchiScreenSelection.js` holds the pure screen-selection, primary-fallback and
shared-edge rules used by `PunchiScreenPolicy` and its tests. `PunchiRecentPresentation.js`
holds the two recent-applications presentations, the four container views and
the fixed container glyph, so the default profile, the profile document, the
settings guards and the dock read one source. `PunchiDefaultProfile.js` is
the canonical first-run profile: launcher catalogue, pinned order, folders,
preference values and validation ranges. A catalogue row with an empty
`desktopId` and a `defaultMimeTypes` string names a role the native catalogue
resolves through `KApplicationTrader`, which is how **Browser** opens this
session's preferred browser instead of a fixed one; the first-run Home container
stores `browseSubfolders: false`; profile version 12 also stores screen,
virtual-desktop and activity selections plus the placement switches; profile
version 13 adds the recent-applications presentation and its container view. `PunchiShellSettings`
starts from it and `reset()` restores a fresh copy; profile version 19 added the
independent clock time and date formats. `PunchiClockPresets.js` owns their stable
identifiers, validation, seconds criterion and brief-date chain.
`PunchiClockFormat.qml` formats an injected date and locale for both the settings
preview and the bar. `PunchiProfileDocument.js` validates the portable JSON
document used by import and export, including the raw saved profile form; it
never evaluates JavaScript.

Profile version 20 adds control-centre section modes and Show all.
PunchiControlCenterItems.js validates the bounded section map and resolves
effective visibility while preserving exclusions.

Profile version 21 adds controlCenterLayout (compact or split), independent of
size. The geometry resolver reports the effective split and column widths.

Profile version 22 adds edgeMargin (0–48 logical pixels, default 4). Fresh
profiles reserve screen space; stored visibility modes remain unchanged.

Profile version 23 adds controlCenterKeepOpen (default false) for the control
centre only, persisted by PunchiSettingsStore for the header toggle.
Profile version 24 separates panelItemModes (auto/shown/hidden) and panelShowAll
from legacy centre exclusions. Disabled legacy entries migrate to centre-only.
PunchiPanelItems.js owns placement validation; PunchiPanelEntries owns the
bounded provider relevance catalogue.
