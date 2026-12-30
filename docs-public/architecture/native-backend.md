# Native backend

Punchi Dock Quickshell cannot implement application launching, window access or
KDE status through QML alone. A native Qt/KDE QML module (`Punchi.Kde`) and a
dedicated window-state executable form the boundary between the QML surfaces and
the desktop. Everything here is an adapter: no visual component imports it
directly.

## Adapter map

```mermaid
flowchart LR
    subgraph QML[QML adapters]
        Launch["Launch and desktop actions"]
        Catalog["Application catalogue"]
        Recent["Recent documents"]
        Places["File places"]
        Media["Media transport"]
    end
    subgraph NATIVE[Native boundary]
        KService["KService, KIO, KWaylandExtras"]
        Stats["Activities Stats"]
        KPlaces["KFilePlacesModel"]
        MPRIS["Plasma MPRIS provider"]
        Tasks["KWindowSystem TasksModel"]
        Updates["UpdateState: PackageKit, fwupd, Flatpak"]
    end
    Launch --> KService
    Catalog --> KService
    Recent --> Stats
    Places --> KPlaces
    Media --> MPRIS
    Tasks --> Markers["Running markers"]
    Updates --> Notice["PunchiUpdateNotice and badge"]
```

## Minimize geometry

The dock cannot pass its Wayland surface to another client, so
`punchi-window-state` creates one transparent layer-shell marker per output
with `zwlr_layer_shell_v1` and publishes each icon rectangle relative to it through
`org_kde_plasma_window_management.set_minimized_geometry`. `RunningApplications`
keeps the resting rectangles and sends only the changes, for applications with
open windows, split into lines the helper accepts. The registration declares
both interfaces; when either is unavailable the shell keeps working and KWin
falls back to its default minimize animation.

The marker is a one-pixel line through the icons, along the dock. KWin's Magic Lamp
takes the direction of the animation from the shape of the panel under the icon,
and when Plasma's task manager also publishes an icon, KWin uses the panel closest
to the window. Wayland does not tell the dock where
its surface is, so a side dock adds the height that Punchi's top panel reserves.
Changing orientation republishes the target even if the icon stays in place.
When a screen disconnects, the dock withdraws its targets and the helper releases
the output and marker. A failed buffer allocation keeps the previous buffer and
size so the next configure event can retry.
An eligible dock that is hidden by auto-hide, Dodge Windows, or a covering menu
keeps publishing its targets instead of withdrawing them on view invisibility:
when settled hidden, rectangles are projected onto the matching output edge
(respecting vertical scroll clipping before clamping). Disabling the dock,
excluding its screen/desktop/activity, reassigning its screen, or destroying it
withdraws the former owner's targets.
A Plasma panel at the top edge is not detected and shifts the target by its height.

## Contract

Native KDE integration is a product requirement. Quickshell hosts the surfaces;
KDE Frameworks and supported KWin interfaces own desktop integration. Adapters
must respect KDE preferences and capability restrictions. Where a capability is
optional, loss of the provider must degrade to a documented state instead of a
crash or a silent false value.

Quickshell uses private Qt APIs, so its binary must match the Qt version it was
built for. A normal KDE, Qt or Quickshell update can therefore invalidate it;
rebuilding addresses a binary mismatch, while a changed API contract needs code
adaptation and regression checks.

## Launch and activation

The `Punchi.Kde` QML module resolves desktop IDs with `KService` and launches
through `KIO::ApplicationLauncherJob`. `KWaylandExtras` requests a
target-specific activation token from the view's actual `QQuickWindow` and input
serial, and KIO receives that token through `setStartupId`. KDE cursor feedback
must come from the desktop rather than a QML imitation.

Accepted dispatch and asynchronous completion are separate signals, so a launch
that was accepted is never reported as completed. `PunchiApplicationStartupGuard`
and native `IsStartup` prevent repeated normal launches while an application is
starting. Explicit desktop actions retain their launch path; middle-click New
Window uses `requestNewInstance` when a native window exists and KIO otherwise.

Desktop actions come from `KService::actions()` for the configured desktop ID,
with hidden, separator and empty-command actions excluded. KDE supplies localized
names and command parsing, and execution uses
`KIO::ApplicationLauncherJob(KServiceAction)`. A separate adapter receives the
menu content's host `QQuickWindow`, capturing its input serial before the popup
closes. No application-specific commands are invented.

New-window eligibility follows Plasma's `SingleMainWindow`,
`X-GNOME-SingleWindow` and duplicate desktop-action rules.
`PunchiApplicationContextService` combines desktop actions with a generic
new-window action and local dock pin settings. Task/window management beyond the
documented set is not implied by these adapters.

## Window access

`punchi-window-state` is a dedicated executable. Its own hidden desktop
declaration scopes KWin interface access to that executable; no generic
Quickshell permission change or compositor bypass is involved. It uses Qt's public
native Wayland registry and KDE's native TasksModel QML contract.

`PunchiWindowModels.qml` is embedded in that executable. It owns separate official
KDE projections for all running windows and visible windows on the current
desktop/activity. The backend emits IDs plus an independent visibility snapshot;
it observes `KWindowSystem::showingDesktopChanged` and uses a short settling delay
for newly placed-window geometry. No titles, PIDs, actions, network services or
extra desktop permissions are added.

The window backend shares `taskidentity` between running snapshots and activation.
It resolves native launcher metadata first, then unambiguous KDE metadata aliases
cached per KSycoca revision. The dock projection consumes canonical identities.

If the helper exits on its own or sends invalid data, `RunningApplications` logs
the reason and launches it again after 1, 2, 4, 8 and 16 seconds, then gives up. A
helper that ran for over a minute resets the count once on exit. An executable
that stays missing during an update uses the same five-attempt budget.

Unavailable access is separate from a ready empty model; registration and lifetime
belong to the running-application markers. Visual window selection, task filters
and shortcuts remain future service/adapter responsibilities.

## Window thumbnails

`punchi-window-state` also owns the bounded static capture used by the in-dock
window preview. A `thumbnail` command carries an application desktop ID and a
request serial; the backend selects the same window the activation path would
use, reads the native window handle internally, and calls KWin's
`org.kde.KWin.ScreenShot2.CaptureWindow` without a cursor or native-resolution
frame. The UUID, title and PID never leave the backend. The registration declares
`org.kde.KWin.ScreenShot2` as a restricted interface for defense in depth even
where the running KWin version does not enforce the declaration for this method.

The reply carries a bounded PNG/JPEG body, its dimensions and a status
(`ok`, `unavailable`, `not-found`, `minimized`, `protected`, `capture-failed`,
`timeout` or `too-large`). `RunningApplications` allows one in-flight request per
serial, times it out, decodes the image into a short-lived
`image://punchi-thumbnail/<token>` provider, and emits only the token and status
to QML. The dock discards a result whose serial or desktop ID no longer matches,
releases the token when the preview closes, and clears the provider when the
backend stops. Snapshots now also include a bounded per-application
`windowCount`; applications with one or more eligible windows open the
dock preview carousel.

This is a static frame, not a live stream. It does not add a PipeWire pipeline,
Plasma `ScreencastingRequest`, X11 thumbnail path, or generic Quickshell
permission change.

## Running markers

`PunchiRunningApplications` is a native process owner that receives desktop-ID
snapshots from `punchi-window-state`; the QML service then matches IDs through the
native application catalog. The snapshot also publishes `activities` and
`currentDesktopIds`; the optional marker filter swaps the running sets for those
values while pinned items remain visible.

Only window data drives the marker: never launch completion, a clicked selection
or process-name polling. That separation keeps a click from claiming a window that
does not exist.

## Updates

Update notices follow the same split without a window of their own.
`UpdateState` is a native read-only aggregation of PackageKit, fwupd and Flatpak.
`PunchiUpdateNotice` owns which desktop ID receives the count and the settings
gate; `PunchiUpdateBadge` is a child of the launcher tile, so the magnification
transform carries it with the icon.

The count is read only through those native interfaces. The dock never asks
Discover, never installs anything, never refreshes package caches and never
requests authorization. PackageKit reports its own backend (`dnf5`, `apt`, `alpm`,
`zypper`), so distribution packages work wherever PackageKit is installed; AUR
helpers and Snap are not queried.

## Media and recent data

The private Plasma MPRIS provider is isolated in one adapter
(`PunchiApplicationMediaAdapter`). `PunchiApplicationMediaService` owns the
transport contract and reusable metadata, so media state is independent of dock
surfaces. Context rows emit intents through the selected-application service.

`PunchiRecentDocumentsAdapter` exposes a native proxy over the Activities Stats
`ResultModel`: the selected desktop ID and current activity scope the five most
recent resources. Rows update through model signals. Recent activation verifies
that the resource is still in the selected model, uses KIO URL arguments and the
popup activation token, and selects the preferred MIME handler when the originating
application cannot open it. Explicit history clearing uses the same
application/current-activity query.

For `FileManager` desktop entries, `PunchiFilePlacesAdapter` exposes a native proxy
over `KFilePlacesModel`. It reads KDE's shared bookmarks, filters hidden places,
preserves native labels and icons, and projects the first group inline with later
groups as navigation entries. Like Plasma, more than seven top-level entries
initially show five plus a remaining count; More and group/back navigation stay in
the same balloon. Activation rechecks visible native membership and the
file-manager category, then sends the native URL through KIO and the existing
activation-token path. Places requiring device setup are disabled; mounting is a
separate capability.

The [official task-menu backend](https://github.com/KDE/plasma-desktop/blob/master/applets/taskmanager/backend.cpp)
and local taskmanager metadata inform these contracts. Recent data uses the public
Activities Stats model API, without importing the private taskmanager applet.

## Owned KWin settings

Punchi Dock Quickshell may change the global KWin minimize effect only after an
explicit user selection, and only within KWin's minimize group. KWin publishes
that group as the nested `exclusiveGroup=minimize` or as
`X-KWin-Exclusive-Category=minimize`; both observed forms are accepted. Before
its first write, it captures the presence and boolean value of every discovered
`Plugins/<effect>Enabled` key in the user-owned
`$XDG_STATE_HOME/punchi-dock-quickshell/owned-settings.json` recovery record
(fallback: `$HOME/.local/state/punchi-dock-quickshell/owned-settings.json`). A
legacy record in the former `punchi-shell/` directory is read only when the new
record does not exist, and the original snapshot is preserved during migration.
The record is written atomically with owner-only permissions before `kwinrc`
changes. If the `kwinrc` sync fails, the unconfirmed in-memory writes are
discarded and the record stays available for retry or a later restore.

Only keys whose effective values differ from the requested state are written, and
unrelated KWin settings are preserved. On clean shutdown and when
`scripts-user/restore-kde.sh` runs, each owned key is restored only if its current
presence and value still match the last state Punchi Dock Quickshell wrote. An
original value is restored when the key was present, or the key is deleted when it
was originally absent. A key that no longer matches the recorded write is
preserved as an external user change and its ownership entry is discarded. The
recovery record stays when restoration or its durable write fails, so the restore
script can retry after an unclean exit.

## Capability limits

One current dependency needing particular attention is
`org.kde.plasma.private.mpris`, the internal Plasma module behind the context
menu's media transport. Window/task integrations and KDE screen-edge behavior also
need testing against the target Plasma/KWin version. Prefer public APIs, keep
internal integrations isolated, and provide graceful unavailability where a
capability is optional.

Real KWin activation, native cursor appearance, physical hot-plug, fractional
scaling and full visual quality remain separate session checks; a passing
offscreen test does not establish them. See
[Compatibility](../getting-started/compatibility.md) for the validated versions.


## Clipboard access

`ClipboardControl` observes `org.kde.klipper` asynchronously and forwards explicit
activation to `/klipper`, `org.kde.klipper.klipper.showKlipperPopupMenu`.
`PunchiClipboardAdapter` exposes availability to the shared top-panel services;
the view emits activation intent. Calls have a two-second timeout, owner changes
invalidate stale state, and calls never auto-start the service. No clipboard
contents enter the presentation catalogue. The private Plasma HistoryModel is
not instantiated: it would load a process-local history and clipboard provider.
The native Klipper popup owns its contents, geometry and dismissal. A private-bus
fake verifies dispatch, unavailability, errors and owner recovery; this does not
prove physical activation or placement in a real session.


## Native audio detail

AudioMixer loads optional plasma-pa runtime types using QQmlComponent's module
loader and returns the actual native filtered models to the audio service. This
isolates private model exports missing from installed QML tooling metadata,
without suppressing diagnostics or copying rows. Missing runtime types expose a
capability error. Writes validate membership in a current native model and reject
nonfinite/out-of-range values; native menus remain KDE-owned. Option requests
must match the exact device/stream model, cannot retarget an open menu, and must
successfully assign every native property before opening. When available in
`org.kde.plasma.private.volume`, AudioMixer also wraps `MicrophoneTest` as an
optional input-device capability: starting a test validates membership in the
native input model, exposes live level/state/errors, and stops/clears/releases
recording and playback streams if the device disappears, tabs switch or the
mixer clears. A fake native-model and fake microphone-test suite covers these
contracts without invoking real device actions or hardware capture. The top-bar
host loads the mixer only during the sound-detail lifecycle and releases its
menu, test streams and models on teardown.

AudioPreferences adapts Remastered's KConfig boundary for plasmaparc. Only explicit
user actions write General/VolumeOsd or General/RaiseMaximumVolume with KConfig
notification; other keys remain intact. It observes external changes and respects
Kiosk immutability. Preference writes are tested only in owned temporary XDG
configuration. The existing compact PipeWire control remains independent of the
optional plasma-pa detail, so a missing private module does not remove default
output control.

## Desktop peek and workspace layouts

`DesktopPeekControl` observes KWin's desktop mode and requests the same toggle
as the Plasma widget. The top bar shares the state between the panel button
and Control Centre tile.

The existing window-state process projects KDE task geometry and desktop
membership through a bounded subscription active only on the Clock Balloon's
Desktops tab. QML clips these rectangles to the output hosting the balloon.
The projection carries no window titles or captured pixels.

## Third-party tray model

`SystemTrayHostControl` registers as a consumer of Plasma's SNI watcher. It
coalesces item invalidations and keeps one property request in flight per
registration. A registration generation prevents callbacks for stale items
from changing a current row. Bitmap sources are scaled to at most 64 physical
pixels per side before encoding for QML.

`PunchiSystemTrayAdapter` and `PunchiSystemTrayService` forward the same native
list model to the view. Registration and visibility changes insert or remove
rows. Icon and tooltip updates change only the corresponding roles. The view
routes actions and resolves menu anchors using the registration key.

## Energy and battery model

`EnergyControl` (`Punchi.Kde`) reads KDE PowerDevil (`org.kde.Solid.PowerManagement`,
`Actions.PowerProfile`, `Actions.HandleButtonEvents`, `PolicyAgent` and
`org.freedesktop.PowerManagement`) on the session bus alongside `org.freedesktop.UPower`
and `org.freedesktop.UPower.PowerProfiles` on the system bus. It never auto-starts
providers, discards replies from earlier owners or read generations, and enumerates
physical UPower battery devices directly because UPower's `DisplayDevice` omits
per-battery `Capacity` health. Profile selection (`Actions.PowerProfile.setProfile`)
requires an advertised choice and waits for native `currentProfile` read-back before
confirming. Manual inhibition uses `InhibitionLease` to hold paired cookies on
`org.freedesktop.PowerManagement.Inhibit` (sleep) and `org.freedesktop.ScreenSaver`
(screen locking), rolling back partial failures and releasing only Punchi-owned
cookies on explicit disable, provider loss or adapter teardown without disturbing
 external inhibitors. `PunchiEnergyAdapter` exposes that boundary to
`PunchiEnergyService`, which maps announced profile labels, applies PowerDevil/UPower
charge-stop threshold normalization and keeps missing health or unknown profiles
explicitly unavailable.

## Weather lookup and native KDE launchers

`WeatherClient` (`Punchi.Kde`) performs HTTPS queries only on user-initiated
city searches (`geocoding-api.open-meteo.com`) or explicit/TTL-gated forecast
refreshes (`api.open-meteo.com`) when a location is configured; unconfigured
sessions make zero network calls. Transfers enforce a 10 s timeout, a 128 KiB
payload cap, WGS84 coordinate validation, and WMO weather-code mapping inside
`PunchiWeatherParser`, while temperature unit defaults follow
`QLocale::measurementSystem()`.

`KdeToolLauncher` expands its fixed allowlist with `kcm_clock`,
`kcm_regionandlang`, and `kcm_kwintabbox` (plus `settingsModuleAvailable()`),
and offers argument-list launchers for KDE's native Weather applet
(`plasmawindowed org.kde.plasma.weather`) and optional `kweather` when present
on `PATH`. `GlobalShortcutHints` adds a read-only `powerProfileShortcut` lookup
for `org_kde_powerdevil` (`powerProfile`), filtering bare hardware keys such as
`Battery` in favor of modified chords like `Meta+B`. It also exposes
`providerAvailable`, `windowSwitcherMainShortcuts`, and
`windowSwitcherAlternativeShortcuts` (all active bindings, genuine unassigned
actions, and unavailable provider reported distinctly) for all eight KWin
`Walk Through Windows*` actions, refreshing via `KGlobalAccel` and D-Bus owner
signals without polling.

## Punchi Radial switcher controller

`KWinRadialSwitcherController` (`Punchi.Kde`) manages KWin's `[TabBox]
LayoutName` independently from `KWinMinimizeEffectController`:

- Ownership persists across Punchi shutdown, logout, and reboot in
  `${XDG_STATE_HOME:-$HOME/.local/state}/punchi-dock-quickshell/radial-switcher-ownership.json`
  (`0600`, atomic `QSaveFile`, `original`/`written`/`pending` crash recovery).
  The destructor never reverts `kwinrc`; recovery runs only on explicit disable
  or uninstall via `punchi-window-state --restore-radial-switcher`.
- During restore, `pending` holds the exact target, including an absent key or
  fallback. If a blocking reconfiguration request fails, uninstall retains the
  package and record. A retry with the same target resends the request without
  rewriting the key. A different external selection takes precedence. When
  KWin is offline, the saved layout applies on the next startup. A successful
  D-Bus request does not confirm that KWin has displayed the new layout.
- Both installers check the Radial UI against `kwin/radial-ui.sha256`. The
  controller embeds that manifest and verifies the installed files before
  activation without executing installed QML or launching a linter. This
  detects missing files, local edits and version mismatches. It cannot verify
  availability of the host's QML modules. Other switchers use their own
  package metadata and are outside this file check.
- Visual preferences are projected to
  `${XDG_CONFIG_HOME:-$HOME/.config}/punchi-dock-quickshell/radial-switcher.conf`
  (`0600`, `[Radial]`, `version=1`) so KWin reads updates on the next `Alt+Tab`
  even when Punchi Dock is closed. Identical-size rapid updates append a newline
  so Qt's `QSettings` `QConfFile` cache never returns stale values.
- `effectiveStyleVerified` reports whether `kwinrc` was parsed cleanly so UI
  warnings only state that the current switcher is unchanged when verified.
- Provenance classification requires corroborated evidence: `"punchi"` requires
  matching ID plus Punchi author/repository URL; `"kde"` matches `@kde.org`,
  official non-store `kde.org` hosts, `bugs.kde.org`, `org.kde.*` IDs, or
  system-root official/heavily localized KDE switchers without conflicting
  external URLs; `"third-party"` requires corroborated external metadata
  (external URL/bug tracker plus non-KDE author, community store host such as
  `store.kde.org`, or external reverse-DNS ID); author-only or website-only
  metadata stays `"unknown"`.
