# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
No version has been published yet: the repository carries no tag and no release.
The tree prepares `0.2.0-beta.1` as its first pre-release; `0.1.47` remains
the legacy development baseline. New pending work accumulates under `Unreleased`.

## Unreleased

### Added

- Show every assigned KDE window-switcher shortcut combination as passive
  capsules in a compact **Settings → Windows → Window switcher → Keyboard
  shortcuts** disclosure, with the forward binding summary, a single
  **Configure in KDE** gear, nested **Alternative switcher shortcuts**, an
  independent **KDE switcher behavior** disclosure, and a helper when several
  combinations are available. Fix the Qt sequence handling that rendered every
  action as unavailable and keep missing or malformed readings distinct from
  explicitly unassigned actions.
- Add **Punchi Orbit**, an optional Punchi Radial mode. Keyboard and wheel
  navigation rotate the selected window to the top. Pointer navigation holds
  the ring in place for selection and closing. **Punchi Radial** remains the default
  and does not rotate. Choose the ring behavior from the two previews in
  **Settings → Windows → Window switcher**. A permanent inline notice explains
  what to do if the switcher still shows the previous design and remains
  visible even with Punchi disabled.
- Show up to 60 seconds of CPU, memory and GPU activity in **Performance**.
  Select a gauge to isolate a shaded, smoothed trace or hover to inspect a sample.
  Tooltips follow samples, explain gaps and identify selectable gauges.
  Configurable temperature, RAM and storage alerts tint individual gauges and
  the details card, with three optional soft pulses for critical readings.
  Hover over a highlighted gauge to see the reading, configured threshold
  and, for disk alerts, available space.
- Fit whole window rows into **Desktops**, mark the active window and expose
  clipped titles on hover or focus. Improve PunchiSound band contrast, focus,
  single-band reset and protection against unintended wheel changes.

- Align the PunchiSound preset dropdown popup width (`PunchiTopBarEqPresetCombo`)
  exactly to its trigger button so the open list matches both edges cleanly.
- Add a physical audio output selector to Dashboard **Media** (anchored on the
  right of the **PunchiSound** header, or below the player when PunchiSound is
  hidden), backed by a passive read-only PipeWire `Device`/`Profile`/`EnumRoute`/
  `Route`/`Metadata` observer (`AudioDeviceObserver`), active-profile filtering
  and Bluetooth Hands-Free (`HFP/HSP`) distinction, marquee long-title scrolling
  respecting reduced motion, hover system descriptions, virtual/DSP exclusion,
  and `es`/`pt_BR`/`de` catalog entries.
- Reorganize Dashboard **Media** and **PunchiSound** controls: place the master
  switch and unified DSP protection pill beside the **PunchiSound** title, give
  **Presets** and **Sound mode** aligned widths with symbolic icons and bolder
  labels, add **Effect** and **Volume** captions to the vertical sliders, and
  move the audio visualizer information button next to **Focus**.
- Unify PunchiSound's **Smart anti-clipping** shield and **Auto adjustment**
  headroom readout into a single compact green protection pill in the equalizer
  header beside the master switch (keeping the live limiter label strictly for
  verified sound modes while giving EQ-only headroom its own honest shield icon
  and locale-formatted `−dB` with tabular digits), freeing full width for the
  mode description and output device rows.
- Redesign **Settings → Popups** with a pinned passive 4-variant preview strip
  (`PunchiPopupVariantStrip`) above the scroll viewport, symbolic section and
  slider icons (plus pure-QML `PunchiPopupFanGlyph`), `%` readouts for balloon
  scale/height, approved `(i)` info tooltips via `PunchiBalloonTooltip`,
  explicit default markers with clickable `Recommended` labels separate from
  `Straight` (`1.3°` on curve angle, `6` on max items), per-slider reset
  (double-click, caption click, or inline undo button), and a disabled hint when
  reduced motion locks animation speed.
- Use the active Plasma/Aurorae close decoration (`PunchiDecorationButton` via
  `PunchiDecorationButtonProvider`, falling back to `window-close-symbolic`) in
  `PunchiPopupHeader` for **Recent applications** and flat folder popups,
  replacing the bare red dot with proper hover/pressed/focus states, and center
  the header title symmetrically.
- Unify Control Centre and bell-popup notification history cards
  (`PunchiNotificationHistoryContent`) with the floating balloon layout and
  introduce shared `components/PunchiNotificationIcon.qml` (real `32 px` icon
  or deterministic theme-tinted initial monogram fallback when an app sends no
  icon): borderless soft-tinted cards (`2 px` `focusColor` ring on keyboard
  focus only), hover/focus-revealed flat `window-close-symbolic` `×`, softened
  body copy up to 4 lines, persisted `urgency` in `history()` with an inset
  `4 px` critical urgency bar (plus screen-reader `Critical` label), and
  `reducedMotion`-gated transitions.
- Refine floating fallback notification balloons (`PunchiNotificationPopupCard`,
  `PunchiNotificationPopupStack`, `NotificationFallbackServer`) without touching
  Control Centre history cards: keep `PunchiBalloonSurface` speech balloons,
  reconcile popups by `notificationId` so surviving delegates keep hover and
  timeout state, resolve missing app icons through `KService` (never overriding
  rejected hostile icons), display a `32 px` app icon left of the text, reveal
  compact trailing-aligned actions on hover with safe backend hover-pause
  (`setPopupHovered` / `clearPopupHovers`), move `"settings"` to a header
  configure gear, stop duplicating labeled `"default"` actions as buttons when
  text is present, guard async activation tokens per notification id (preventing
  double invocation on `resident` alerts), and add inset `4 px` critical and
  `2 px` linear timeout bars. Includes `es`/`de`/`pt_BR` translations.
- Add **Settings → Menu → Session controls** (`menuShowSessionControls`, on by
  default, active in **Compact** mode) so users who already keep session actions
  in the top panel can hide the menu's session capsule while keeping the compact
  search circle centered with its hover and elastic merge animations. Includes
  `es`/`de`/`pt_BR` translations.
- Add an independent sound mode switch with per-output recall. Label the
  automatic gain adjustment beside the mode hint, use a reset icon, and
  show a fixed volume gradient with a 100% marker.
- Let quieter passages benefit from volume above 100% in PunchiSound modes.
  Apply progressive stereo peak reduction and show its current value in dB.
- Add **PunchiSound** audio modes, vertical **Intensity** control (`0–100%`),
  in-process 4× oversampled stereo-linked lookahead true-peak limiter
  (`PunchiSoundDsp` via paired PipeWire streams, buffer-confirmed
  **Smart anti-clipping** badge), collapsible **Advanced audio** disclosure
  (listening precautions, research methodology, and credits for PunchiSoft /
  Cristian Munoz with technical assistance from OpenAI Codex), and
  **Settings → General → Notices and warnings → Show audio popup warnings**
  (`audioWarningsEnabled`, on by default) showing 5-second click-through native
  Punchi overlays (`PunchiAudioWarningService`, `PunchiTopBarAudioWarningOsd`)
  on first explicit mode activation per profile and when volume crosses above `100%`
  with hysteresis, plus additive `soundMode`/`intensity` persistence, shared-node
  port safety reset, `punchisound_dsp` C++ qualification tests, and
  `es`/`de`/`pt_BR` translations.
- Add a selectable **Media player layout** (`topBarClockMediaLayout`: **Classic**
  default or **Side artwork**) in **Settings → Panel → Clock & Dashboard →
  Media** with a compact preview of the selected cover, spectrum and controls
  (`PunchiTopBarMediaLayoutPreview`), reordering Dashboard → Media into a
  left artwork column (preserving Rounded/CD 1:1 and Cassette landscape
  aspect ratios) paired with metadata, progress-aligned PipeWire spectrum, wavy
  progress track, and transport controls on the right (with narrow-balloon
  `< 420 px` fallback and `es`/`de`/`pt_BR` translations).
- Add a 6-band **Audio equalizer** to the Clock Balloon **Media** tab
  (`topBarClockMediaEqualizerEnabled`, shown by default and hideable
  from **Settings → Panel → Clock & Dashboard → Media**, with audio processing
  off until switched on in one click): uses a pair of PipeWire streams with
  `libpipewire-module-filter-chain` as a fallback (`filter.smart = true`,
  `node.passive = true`, `AudioEqualizerControl` in `Punchi.Kde`) with zero
  persistent files under `~/.config/pipewire/` and without replacing the user's
  default sink. Includes 6 spaced bands (`60 Hz`, `170 Hz`, `400 Hz`, `1 kHz`,
  `3.5 kHz`, `10 kHz`, `-12..+12 dB`, `0.5 dB` steps), 14 EQ curves plus **Custom** (**Flat**,
  **Powerful**, **Bass Boost**, **Vocal**, **Rock**, **Soft**, **Pop**,
  **Electronic**, **Hip-hop**, **Jazz**, **Classical**, **Acoustic**,
  **Less bass**, **Less treble**),
  automatic preamp attenuation (the fallback uses `SPA_PROP_channelVolumes`
  with a cut-only clamp), 40 ms anti-click gain ramping, 4 configurable slider color
  styles (`topBarMediaEqColorMode`: **Continuous gradient**, **Plasma theme**,
  **Solid by level**, **Custom color** via `topBarMediaEqCustomColor`),
  bounded per-output saved profiles (`topBarMediaEqProfiles`, `<= 32` entries
  by PipeWire `node.name`), VM and external-EQ exclusion, automatic bypass on
  HFP/HSP call, mono, surround, or passthrough modes, and `es`/`de`/`pt_BR`
  translations.
- Add **Accordion mode** for automatic tray icon hiding (`topBarTrayAutoHideEnabled`, off by
  default; `topBarTrayRevealAnimation`, defaulting to **Elastic** with
  **Slide**, **Fade**, **Slide and fade**, and **None**): collapses automatic
  non-pinned panel indicators and third-party tray items behind a local
  per-screen horizontal chevron (`PunchiTrayRevealController`,
  `PunchiTopBarTrayRevealGroup`) with hover-only mouse reveal (120 ms / 450 ms,
  no click latch), keyboard and direct-touch accessibility, elastic overshoot
  capacity reservation (`PunchiTrayAutoHidePolicy`), press/release registration
  binding on tray buttons, and critical-control hold (`criticalHold` in
  `PunchiPanelVisibilityController`) keeping verified active Spectacle
  recordings, KDE Portal screen-casts, in-use cameras, and printer errors fixed
  and operable even on auto-hidden or dodge-windows panels or when set to
  **Always hidden**. Fullscreen keeps the panel and its reveal edge inactive
  on the covered screen. Includes Settings controls with a static schematic preview
  (`PunchiTopBarTrayAutoHidePreview`) and `es`/`de`/`pt_BR` translations.
- Add **Punchi Radial**, an opt-in standalone `KWin/WindowSwitcher` package
  (`kwin/punchi_radial/`) with bounded pagination (`<= 10` delegates per page
  even with 500 windows), keyboard/pointer navigation, guarded close actions
  (`×`, middle-click, non-repeating `Delete`), 5 animation modes aligned with
  `PunchiMotion.js`, and a zero-shape fallback (`RadialFallback.qml`).
  Includes persistent `[TabBox] LayoutName` ownership in
  `radial-switcher-ownership.json` (independent from `minimizeEffect` and
  `restore-kde.sh`), hardened provenance classification (`punchi`, `kde`,
  corroborated `third-party`, neutral `unknown`), atomic `0600` visual
  preference projection (`radial-switcher.conf`), safe CMake and
  `scripts-user/setup.sh` installation/removal protecting `[TabBoxAlternative]`,
  extended read-only 8-action shortcut hints in `GlobalShortcutHints`,
  `kcm_kwintabbox` launch support in `KdeToolLauncher`, a staged
  **Settings → Windows → Window switcher** card with static schematic preview
  (`PunchiRadialDiagramPreview`), and `es`/`de`/`pt_BR` translations.
- Persist the chosen KWin minimize effect in the profile (`minimizeEffect`,
  defaulting to **Follow KDE** so `kwinrc` stays untouched until chosen),
  connect **Settings → Windows → Minimizing** to the draft **Apply** flow,
  reapply saved selections on startup, and keep restoring KDE's previous value
  when returning to **Follow KDE** or on clean shutdown.
- Add a separate framed **Dashboard settings** gear button next to the Clock
  Balloon tab bar (`PunchiTopBarClockBalloon`) that opens **Settings → Panel →
  Clock & Dashboard** at **Weather temperature unit** from any tab. Unifies
  Control centre and Clock Balloon routing through a single semantic
  `panelSettingsRequested(section)` signal, updates `PunchiSettingsWindow` to
  avoid default-focus races and stale pending targets, and adds localized labels
  in `es`, `de`, and `pt_BR`.
- Localize native C++ status, error, and shortcut strings across the shipped
  Latin American Spanish (`es`), Brazilian Portuguese (`pt_BR`), and German
  (`de`) catalogs, and verify source-to-catalog parity across QML, JavaScript,
  and C++.
- Add offline public holidays to the Dashboard and standalone calendars using
  `KF6::Holidays` (`HolidayProvider`, `PunchiHolidayAdapter`,
  `PunchiHolidayService`), adding `kf6-kholidays-devel` / `libkf6holidays-dev` /
  `kholidays` to `scripts-user/lib/setup-deps.sh`. Adds a **Calendar**
  subsection under **Settings → Panel → Clock & Dashboard → Dashboard & Media**
  (`topBarCalendarHolidaysEnabled`, `topBarCalendarHolidayRegion`), detects
  the country from `topBarWeatherLocation`, system timezone, and system region,
  renders holiday day numbers in theme-aware red, adds a red ring when a
  holiday falls on today, and shows holiday names in a hover tooltip.
- Add `PunchiBalloonTooltip` hints to icon-only Control centre buttons
  (Volume OSD/settings/mute, Theme, Wi-Fi, and Bluetooth), correct the
  weather-unit `System locale` translation in `es`/`pt_BR`/`de`, replace the
  passive power-profile color swatches with a clickable circular color picker
  (`PunchiColorModeControl`, supporting both semantic presets and opaque
  `#RRGGBB` hex colors), and fix the `Detected recursive rearrange` layout
  warning in `PunchiControlCenterTiles`.
- Add auto-detecting runtime localization with universal Spanish (`es`, labeled
  `Español (Latam)`), Brazilian Portuguese (`pt_BR`), and German (`de`) catalogs,
  a `Language` selector in **Settings → General**, and strict semantic +
  line-shift catalog validation (`TranslationController`, `PunchiDockLanguageSettings`,
  `translations/punchi_es.ts`, `translations/punchi_pt_BR.ts`,
  `translations/punchi_de.ts`, `tests/localization_test.py`,
  `tests/translation_controller_test.cpp`). In **Automatic** mode, regional
  Spanish (`es_CL`, `es_AR`, `es_MX`, `es_ES`, `es_419`) and German (`de_DE`,
  `de_AT`, `de_CH`) locales resolve to their universal base catalog while
  `pt_BR` matches Brazilian Portuguese, falling back to English when no catalog
  matches. The validator mirrors the plasmoid checks: self-tests its detectors,
  forbids `i18n*()` calls and non-English source strings, rejects duplicate keys,
  unfinished/empty/vanished/obsolete entries, source-prefix contamination,
  placeholder mismatches (with multiplicity), and cross-catalog key drift, and
  confirms line shifts produce byte-identical `.qm` output.
- Add a **Fan** card to **Settings → Popups**: maximum items (3 to 12), curve
  angle (−3° to 3° per item, negative to the left) and animation speed (50 % to
  200 %). They apply to every fan; `popupFanRowLimit`, `popupFanRowAngle` and
  `popupFanSpeedPercent` are optional profile fields whose defaults keep the
  previous arc.
- Expose KWin's global window minimize effect under **Settings → Windows →
  Minimizing** reusing the shared `KWinMinimizeEffectController`, and reserve
  submenu chevron width in the dock context menu so **Minimize Windows Using**
  and **Position on Screen** no longer truncate (`PunchiDockWindowsSettings`,
  `PunchiSettingsView`, `PunchiSettingsWindow`, `shell.qml`,
  `PunchiDockContextContent`).
- Add notification click-to-open and Wayland activation parity for the opt-in
  fallback notification server: emit D-Bus `ActivationToken(id, token)` via
  `KWaylandExtras::xdgActivationToken` before `ActionInvoked` with bounded
  250 ms timeout and lock/release guards, sanitize and keep `desktop-entry`
  and `hasDefaultAction` in session-only live/history state, expose clickable
  keyboard-operable history cards in the bell popover (retaining items after
  click), fall back to activating an existing window via
  `WindowActivation::requestActivate`, and show a centered click-through OSD
  (`%1 is not open.` / `App is not open.`) sharing `PunchiOsdSurface` with the
  Caps/Num Lock overlay when the app has no open window
  (`NotificationFallbackServer`, `PunchiOsdSurface`, `PunchiTopBarKeyLockOsd`,
  `PunchiTopBarNotificationOsd`, `PunchiNotificationPopupCard`,
  `PunchiNotificationPopupStack`, `PunchiNotificationHistoryContent`,
  `PunchiTopBarServices`, `PunchiTopBarView`, `PunchiTopBarHost`).
- Add a bottom-dock multi-window preview carousel (`A16`) backed by exact
  window handles for group listing, capture, strict activation, and closing
  without falling back to sibling windows, extract shared wheel paging and
  indicator dots (`PunchiPaging.js`, `PunchiPageDots`), and preserve single-window
  previews and the ungrouped icon fallback (`PunchiDockView`,
  `PunchiDockWindowPreview`, `PunchiControlCenterTiles`, `RunningApplications`,
  `WindowActivation`, `punchi-window-state`).
- Add guide ticks and `Recommended` markers uniformly across all Settings
  sliders (`PunchiSettingsScaleControl` and `PunchiSettingsIconSizeControl`
  now sharing one component for **Size**, **Edge distance**, **Popup size**,
  **Popup height**, **Grid**, **List and detail**, **Fan**, **Background
  opacity**, **Menu icon size**, **Panel height**, **Top panel icon size**, and
  **Control centre custom width**; **Magnification** retains `No / Small / Large`
  ticks).
- Add a subtle vertical recommended marker to **Panel height** and **Icon size**
  sliders (`PunchiSettingsScaleControl`, keeping the plain `Recommended`
  label), stack unconfigured Weather card actions into two non-clipping rows
  (`PunchiTopBarWeatherCard`), switch the Dashboard **Power profile** card to
  icon-only segments with the active mode in the header and
  `battery-profile-balanced-symbolic` (keeping full labels in **Performance**),
  and show the configured menu shortcut dynamically in **Settings → Menu →
  Menu behaviour** (disabled when unset while preserving the saved toggle).
- Add a lazy-loaded, `workArea`-clamped notification history balloon under the
  existing top-panel bell when the opt-in fallback server owns
  `org.freedesktop.Notifications` and in-memory history is enabled
  (`PunchiNotificationHistoryContent`, `NotificationFallbackServer`), adding
  in-place `replacesId` updates, per-item `removeHistoryItem`, an `unreadCount`
  badge cleared on open/clear/lock, plain-text rendering with safe allowlisted
  icons, and a single 60-second timestamp timer that runs only while open.
- Add an opt-in, default-off, top-panel-only fallback
  `org.freedesktop.Notifications` server (`NotificationFallbackServer`,
  `PunchiNotificationFallbackAdapter`, `PunchiNotificationFallbackService`,
  `PunchiNotificationPopupStack`) that never replaces an existing owner
  (`DontQueueService | AllowReplacement`), fails closed on screen lock or
  unknown lock state, supports plain-text popups (max 3), actions, bounded
  queues (32 live / 256 KiB), caller-scoped KDE `Inhibit`/`UnInhibit`/`Inhibited`,
  and optional default-off in-memory session history (50 records / 512 KiB,
  cleared on lock, handover, opt-out, and shutdown).
- Add a passive top-panel **Keyboard locks & input** indicator, transient
  centered KDE symbolic OSD (`PunchiTopBarKeyLockOsd`, unloaded after fading
  out), and balloon (`KeyboardLocksControl`, `PunchiKeyboardLocksAdapter`,
  `PunchiKeyboardLocksService`, `PunchiTopBarKeyLocksControl`) reading
  `/sys/class/leds/*::capslock` and `*::numlock` without grabbing input,
  detecting running `Fcitx5`/`IBus` daemons passively, and providing native
  links to **Input Method Settings**, **Accessibility & Dwell Clicking**
  (`kcm_access`), and **Keyboard Settings** (`kcm_keyboard`).
- Add a native top-panel **Printers** indicator and print-job balloon
  (`PrinterControl`, `PunchiPrinterAdapter`, `PunchiPrinterService`,
  `PunchiTopBarPrintersControl`) backed by runtime `libcups.so.2` over
  `/run/cups/cups.sock` off the UI thread (no build-time `cups-devel`
  dependency), listing printer states and active jobs with **Cancel job** and
  links to `plasma-print-queue` and `kcm_printer_manager` (`Automatic` when
  printers or active jobs exist, `Always show`, or `Hidden`).
- Add a shared passive centered `PunchiBusyIndicator` component (pausing when
  hidden or inactive and switching to a static themed indicator under reduced
  motion) and integrate it into Dashboard weather initial/city-switch/unit-switch
  forecast loading (with forecast fetch-key identity in `WeatherClient` and
  `PunchiWeatherService`) and shared dock folder containers (distinguishing
  initial load and navigation from incremental live updates via
  `FolderContents::ready`).
- Add a passive top-panel **Camera** privacy indicator and status balloon
  (`CameraMonitorControl`, `PunchiCameraMonitorAdapter`,
  `PunchiCameraMonitorService`, `PunchiTopBarCameraControl`) observing PipeWire
  `Video/Source` and `Stream/Input/Video` node metadata (excluding
  `media.role=Screen` screencasts and never opening camera hardware), lighting
  up in `Automatic` mode only while a camera is actively streaming.
- Add a native top-panel **Plasma Vault** indicator and vault balloon
  (`PlasmaVaultControl`, `PunchiPlasmaVaultAdapter`, `PunchiPlasmaVaultService`,
  `PunchiTopBarVaultControl`) over `org.kde.kded6` (`/modules/plasmavault`,
  `org.kde.plasmavault`) with live vault status tracking, **Unlock / Lock**,
  **Open in file manager**, **Configure**, **Lock all**, **Import**, and
  **Create new vault** actions (`Automatic` when vaults exist, `Always show`,
  or `Hidden`).
- Add a native top-panel **KDE Connect** indicator and device balloon
  (`KdeConnectControl`, `PunchiKdeConnectAdapter`, `PunchiKdeConnectService`,
  `PunchiTopBarKdeConnectControl`) over `org.kde.kdeconnect` with paired device
  discovery, live battery updates, Ping, Find My Phone (ring), SFTP browsing,
  and `kdeconnect-app` launch (`Automatic` for reachable paired devices, `Always
  show`, or `Hidden`).
- Add a native top-panel **Keyboard layout** indicator and switcher
  (`KeyboardLayoutControl`, `PunchiKeyboardLayoutAdapter`,
  `PunchiKeyboardLayoutService`, `PunchiTopBarKeyboardControl`) over KWin's
  `org.kde.keyboard` (`/Layouts`, `org.kde.KeyboardLayouts`) D-Bus service,
  showing a short-code badge (`Automatic` for 2+ layouts, `Always show`, or
  `Hidden` in Settings), layout-picker balloon with `kcm_keyboard` access, and
  middle-click/wheel layout cycling.
- Add a top-panel hidden tray icons overflow chevron and lazy popup
  (`PunchiTopBarTrayOverflowContent`, `topBarTrayOverflowButton`) backed by
  `SystemTrayHostControl.allItems` for `Passive` and user-hidden SNI apps, with
  saved per-application visibility (`topBarTrayItemModes`: Automatic, Always
  show, Always hidden), chevron attention indicator, one-click pin action, and a
  **System tray applications** card (`PunchiTopBarTraySettingsCard`) in
  **Settings → Panel → Top panel**.
- Add **Airplane Mode** (`PunchiAirplaneModeService`, `controlCenterTile-airplane`,
  coordinating Wi-Fi, Bluetooth, and NetworkManager `WwanEnabled` with prior radio
  snapshot restore and automatic hotspot teardown) and native **Wi-Fi Hotspot**
  support (`NetworkRadioControl` via `org.freedesktop.NetworkManager` AP mode
  `AddAndActivateConnection`/`ActivateConnection`/`DeactivateConnection`,
  `controlCenterTile-hotspot`, and an inline drawer and configurator inside
  `PunchiTopBarConnectivityDetail`) without shell calls or local passphrase
  persistence.
- Add page dots, previous/next buttons, wheel paging, and automatic scroll to
  newly created desktops when more than 4 virtual desktops exist in the Clock
  Balloon **Desktops** strip (`PunchiTopBarClockDesktops`).
- Add a subtle condition-reactive sky gradient and watermark backdrop to the
  Clock Balloon Dashboard **Weather** card (`PunchiTopBarWeatherCard`) using
  existing forecast state with `reducedMotion` support and zero extra memory or
  network cost.
- Add inline quick-launch app pinning (`controlCenterPinnedApps`, up to 10 apps)
  to Control Centre `+` slots via `PunchiTopBarQuickAppPicker` and
  `PunchiControlCenterSettingsCard`, a **Display Configuration** tile
  (`org.kde.kscreen.osdService` `showActionSelector`) between sleep inhibition
  and screenshot, and **Attach on window contact** (`topBarFloatingAttachOnContact`)
  to smoothly dock the floating top panel into a full-width ribbon using Plasma's
  `SystemPalette.window` tone and animated adaptive opacity (`topBarOpacity`
  defaulting to `"adaptive"`).
- Add the shared power profile selector to the Clock Balloon's Performance tab
  while keeping its content within the Dashboard height at the standard width.
- Add battery status and shortcut hints to the energy balloon. Support middle
  click for manual sleep and lock inhibition, wheel input for power profiles,
  and a right-click balloon with energy information, an optional percentage
  chip next to the battery icon, and power settings.
- Add Peek at Desktop to Control Centre, with an optional button at the panel's
  right edge. Show the window layout for each virtual desktop in Clock Balloon.
- Add a decoration-themed top-right **Close window** button (`PunchiDecorationButton`,
  `role: "close"`, Aurorae theme SVG with contrasting `window-close` fallback) to
  closable single-window dock previews (`PunchiDockWindowPreview` /
  `PunchiDockView`), closing via `requestWindowAction(..., "close", null)` without
  activating the launcher.
- Add a direct **Block sleep and screen locking** (`inhibit`) shortcut tile in
  Control Centre (`PunchiControlCenterTiles`) before **Screenshot**, toggling
  PowerDevil manual inhibition in one click like Do Not Disturb without closing
  the popup.
- Add selectable **Media** artwork styles (`topBarClockMediaArtworkStyle`:
  `rounded`, `cassette`, `cd`) in `PunchiTopBarMediaArtwork` (clipped in a
  single analytic SDF pass via `Kirigami.ShadowedTexture` and
  `Kirigami.ShadowedRectangle`, animated on playback unless hidden, paused, or
  reduced-motion, and configurable in **Settings → Panel → Dashboard**).
- Add colorful native icons, a per-volume **`...`** expandable actions drawer
  (**Check for errors** via `UDisks2.Filesystem.Check` and installed
  `solid/actions/*.desktop` device actions launched via `KIO::CommandLauncherJob`),
  and bounded scrollable height for the top-bar Storage balloon (`PunchiTopBarEntryContent`
  + `PunchiTopBarStorageControl`).
- Add **Power profile** switcher (`PunchiTopBarPowerProfileCard` inside
  `PunchiTopBarClockDashboard`), including live `KGlobalAccel`
  `org_kde_powerdevil/powerProfile` shortcut keycaps (`PunchiShortcutKeycaps`),
  configurable active profile colors across Dashboard, Control Centre's Energy
  tile, and panel indicator (`Settings → Panel → Dashboard`, defaulting to red
  Performance, normal Balanced, blue Power Save), `kcm_powerdevilprofilesconfig`
  link, Weather card (`PunchiTopBarWeatherCard`, `WeatherClient`,
  `PunchiWeatherParser`, `PunchiWeatherService`) with unconfigured notice, inline
  Open-Meteo search, 3-day forecast, optional Clock Well weather pill
  (`topBarClockShowWeatherPill`), temperature unit (`topBarWeatherUnit`), and
  native KDE launchers (`plasmawindowed org.kde.plasma.weather`,
  `kcm_regionandlang`, `kcm_clock`, optional `kweather`).
- Add the centered **Clock Well** trigger (`PunchiTopBarClockTrigger`) with
  optional live CPU `%` and active MPRIS equalizer standby pills and a
  4-tab **Clock Balloon** (`PunchiTopBarClockBalloon`: **Dashboard**,
  **Performance**, **Media**, and **Desktops**), while preserving classic
  **Right** alignment and standalone **Calendar** popup options in **Dock
  settings → Panel → Clock** without restart.
- Add gated native host and telemetry controls (`DistributionInfo`
  session/uptime, `SystemTelemetryControl` sampling `/proc`, `/sys`, and
  `QStorageInfo` only while an open view subscribes), KWin
  `org.kde.KWin.VirtualDesktopManager` switching/create/remove controls
  (`VirtualDesktopControl`) with screen-proportioned (`16:9`) desktop cards,
  and a gated 24-band PipeWire monitor spectrum analyzer (`AudioSpectrumControl`,
  `PW_KEY_STREAM_MONITOR`) active only while the **Media** tab is open and
  playing with a multicolor Plasma-theme gradient by default (configurable back
  to monochrome).
- Add a **Show third-party system tray apps** top-bar strip
  (`topBarThirdPartyTrayEnabled`, enabled by default and toggleable in Settings)
  backed by a strictly passive `StatusNotifierHost-<pid>` client
  (`SystemTrayHostControl`) that leaves `org.kde.StatusNotifierWatcher` and
  Plasma's tray untouched and supports theme icons, `IconPixmap` data URIs,
  `Activate`, `SecondaryActivate`, and `DBusMenu`.
- Add a persistent manual Do Not Disturb toggle (`plasmanotifyrc`
  `[DoNotDisturb] Until` via `KConfigWatcher` / `KConfig::Notify`) inside the
  Do Not Disturb detail while preserving Plasma's `org.freedesktop.Notifications`
  ownership and leaving external app or fullscreen inhibitors untouched.
- Enable connecting to unsaved Wi-Fi networks directly from **Available** rows
  in the shared Networks detail: open/OWE networks connect in one click,
  PSK/SAE networks prompt for a passphrase inline and invoke NetworkManager
  `AddAndActivateConnection` without storing secrets in logs or config files,
  and Enterprise/unsupported networks open KDE Network Settings.
- Enable switching to saved Wi-Fi networks directly from **Available** rows in
  the shared Networks detail by pointer or keyboard, with per-row pending
  progress, duplicate-request suppression, confirmed active-card updates, and
  explicit failure feedback with KDE Network Settings fallback.
- Add a Night Light enable/disable toggle (`kwinrc [NightColor]` + KWin
  reconfigure) and a conditional intensity slider (`0–100%` mapped to
  `6500 K–1000 K` with live `KWin.NightLight` preview and teardown cleanup) in
  **Brightness and Color**, shown only while Night Light is active.
- Add explicit input-device microphone test controls (`MicrophoneTest` in
  `AudioMixer`, `PunchiAudioMixerService`, `PunchiTopBarAudioRow` and
  `PunchiTopBarAudioDetail`) with live level meter, record/playback/clear actions
  and automatic stream teardown on tab switch, device removal or close.
- Add an **Abbreviated day and month** (`named-abbreviated`, e.g. `jue 3 dic`)
  top-panel clock date preset and use it as the intermediate narrow-bar
  fallback for `named-short`.
- Add the **Power and battery** top-panel indicator, Control Centre tile fallback,
  and detail view (`PunchiTopBarEnergyControl`) with advertised power-profile
  selection, per-battery charge/health/threshold rows, manual sleep and
  screen-locking inhibition toggle (including panel middle-click), external-monitor
  lid note, active external inhibitions, and `kcm_powerdevilprofilesconfig`
  settings launch.
- Add a decorative MPRIS progress wave while playing, retaining the native seek
  slider and stopping decorative motion for hidden, paused or reduced-motion cards.
- Add a persistent Keep open header toggle for both control-centre designs,
  preserving explicit close actions and nonexclusive keyboard focus.
- Add a square-artwork MPRIS card with capability-gated transport, real track
  position and guarded seeking. Automatic contextual controls use one visible
  location, returning to the centre when their panel indicator cannot fit.
- Add a dedicated sound detail with native KDE device/application models,
  per-object volume and mute, default-device selection and native option menus.
  Keep tab geometry stable, restore rejected slider values, prevent stale drag
  transfers and validate native menu destinations before opening.
- Add panel and centre access to the running native Klipper popup, without
  duplicating clipboard ownership or history.
- Add compact and split control-centre designs with a settings preview,
  adaptive secondary utilities and shared native providers.
- Add per-section control-centre visibility and Show all with preserved exclusions,
  profile migration, contextual media/storage states and detail scan cleanup.
- Add **Edge distance** to Settings → Dock → Appearance: the gap between the dock
  and its screen edge, adjustable live from 0 to 48 px and applied on the bottom,
  left and right edges. A fresh profile keeps 4 px and reserves its space
  (**Always visible**), so an existing Plasma panel no longer covers the dock.
  The value is stored as profile format version 22; an older profile keeps the
  previous gap.
- Add independent **Clock → Time** and **Clock → Date** formats to Settings →
  Panel, with a live preview: system or 24-hour time with optional seconds, and
  system, numeric, named or hidden dates. Older profiles keep the regional short
  formats. A narrow bar falls back from the full date to its brief form and then
  to time only, while the tooltip and accessible name keep the full timestamp.
  The choice applies live, persists and is exported as profile format version 19.
- Translate the setup menu into Spanish for Spanish locales and add a numbered
  picker for local branches. Try a branch from its worktree, including local
  edits, and use the local `main` branch for interactive install and build.
- Add a **Search button and session controls** choice to Settings → Menu.
  **Normal** keeps the reference header; **Compact** replaces it with a search
  circle and a session capsule (Suspend, Restart, Shut Down, Log Out). Starting a
  search grows the circle with the reference's elastic motion, closes the gap and
  absorbs the collapsing capsule while the field fades in; Escape, the in-pill
  circular **✕** control or a click outside splits the islands again, and a second
  Escape or click closes the menu. Both islands paint the Plasma theme surface with
  one outline: subtle while separated and focused while merged or keyboard-focused.
  A pointer hover uses the configured menu hover animation and the hand cursor;
  keyboard focus alone paints the outline. Session actions ask for confirmation in
  KDE's own dialog, follow the provider's capabilities and share the top panel's
  session service. The choice applies live, respects reduced motion and is saved as
  profile format version 18.
- Add a **Hop** choice to Settings → Menu → Hover animation for the application
  cells. The pointer makes the glyph jump: it scales up with a bounded ease,
  launches and stretches, falls with gravity acceleration, lands with squash and
  settles with a clean curve, with the label and card still. The jump pivots at
  the icon base and keeps its GPU layer only while it runs; reduced motion leaves
  the cell at rest. **Hop** is the first-run default, and a profile that already
  saved a choice keeps it.
- Add an **Edit tiling layout** button to a new Settings → Windows category. It
  invokes KWin's native `Edit Tiles` action through KGlobalAccel — the same
  editor `Meta+T` opens — and is disabled while KWin, the KGlobalAccel service or
  that exact action is unavailable. KWin owns and persists every layout change
  made in the editor; Punchi writes no tiling key, spacing or recovery record.
- Grow a single-window launcher into an in-dock **window preview** after a
  500 ms dwell, with the neighbouring icons yielding space and the same
  reversible progress closing from its current geometry. The captured frame is a
  bounded static KWin `ScreenShot2` image, not a live stream; minimized,
  protected, unavailable or closed windows keep the normal icon. **Settings ->
  Dock -> Window previews** selects both-axis growth (default) or width-only
  growth, applies live and is saved with the profile. Multi-window applications
  keep their normal icon until the two compared interaction variants are chosen.
- Add independent **Screens and desktops** filters to Settings → Panel. The
  panel can follow the dock, use all screens, or keep its own selected connector
  list, and can filter virtual desktops and activities independently of the
  dock. Old profiles default to following the dock and showing on all desktops
  and activities. The Panel settings card identifies disconnected saved
  outputs and the temporary fallback.
- Open Wi-Fi and Bluetooth details from their quick-control tiles with a
  reversible transition. Show provider-reported networks and devices and keep
  separate actions for the KDE settings, the radio switch and Bluetooth pairing.
  The Wi-Fi detail now enables NetworkManager scanning while it is open, lists
  the visible networks with signal and security, sorts the connected network
  first and offers **Scan for networks**; the scanner stops when the detail
  closes. A provider without scanner support keeps its known networks and hides
  the scan action, and an unavailable network provider opens KDE's network
  settings from the Wi-Fi tile. The Wi-Fi and Bluetooth tiles accept the detail
  action across the whole card, including their padding, while the switch and
  gear keep their own presses; each network row uses the same menu hover band.
  Connecting unsaved networks and entering passwords remain in Plasma.
- Add the independent **Top bar over Punchi Menu** preference in Settings →
  Panel. It defaults to off for new and old profiles; the top bar hides while
  the fullscreen menu and its closing fade are mapped but preserves its
  exclusive reservation, and uses a deterministic Overlay layer when enabled.
  The bottom dock's **Dock over the menu** setting no longer controls the top
  bar.
- Expand the top-panel **Punchi menu** with About This Computer, System Settings,
  Discover, the existing Applications and Dock Settings, a lateral Recent Files
  submenu backed by KDE's file history, System Monitor with the Applications
  page, and session actions through `org.kde.kworkspace.SessionManagement`.
  Restart, Shut Down and Log Out use KDE's `ForcePrompt`; unavailable
  capabilities and the absent Force Quit flow stay explicit.
- Add **Auto, Small, Medium, Large, Full height and Custom** control-centre size
  modes. Auto picks the largest fitting profile from the usable space; Full
  height fills below the anchor; Custom keeps the 21-unit base and applies a
  persisted 75–150 % width. Old profiles that stored only the scale load as
  Custom/Medium with the same percentage.
- Add **Punchi menu button** customization in Settings → Panel: choose a theme
  icon through the shared picker, restore `start-here-kde`, hide the label, and
  set a one-line custom text with a Punchi fallback. The choice applies live and
  is exported with the profile; unavailable icons fall back without losing the
  stored preference.
- Add a read-only **Do Not Disturb** row to the top-panel quick controls. It
  shows Plasma's effective `Inhibited` state and opens Plasma's notification
  settings; no public setter exists for Plasma's persistent mode, so the panel
  does not fake a switch or take over notifications.
- Add a **Now playing** row to the top-panel quick controls through Quickshell's
  public MPRIS service. It prefers a playing player, shows the announced track
  and artist, enables only the previous/play/next actions the player reports, and
  hides when the session has no player.
- Add top-panel **brightness** through PowerDevil's per-display
  `org.kde.ScreenBrightness` interface. The quick controls show the internal
  display first, clamp the slider to the provider range, confirm the value by
  reading it back and disable the row when no controllable display exists. There
  is no generic sysfs write.
- Add an optional top panel, off by default, with **Settings → Panel → Show top
  panel**. One bar per screen selected for the dock reserves its height and hosts
  a Punchi menu (Applications and Dock settings), KRunner search, a quick-controls
  center and a clock with a monthly calendar. Disabling the switch, removing a
  screen or stopping Punchi releases the surface, its popups and the reserved
  space without restarting. The optional `topBarEnabled` profile field keeps the
  format version; a profile without it restores the panel off.
- Add top-panel quick controls that report only provider-confirmed state: PipeWire
  volume and mute of the default sink, NetworkManager Wi-Fi through Quickshell,
  BlueZ Bluetooth adapter presence, power and blocking, and removable UDisks2
  storage. Credentials, pairing and device configuration stay in KDE; storage
  distinguishes unmounting one filesystem from safely removing a whole drive,
  never forces, ejects or powers off, and keeps busy, rejected and disconnected
  results explicit.
- Right-click a PunchiMenu tile, or press the Menu key on the current cell, for
  the application's own actions: the desktop entry's actions, Places, Recent
  Files with Forget Recent Files, Open New Window, Pin to Dock or Unpin from
  Dock, and Edit Application through KMenuEdit. Each row appears only when KDE
  reports that capability for the application.
- Make a minimized window travel to the dock icon: the window helper publishes
  each launcher's resting rectangle through KWin's minimize-geometry protocol, so
  the compositor's effect targets the matching icon. It is independent of the
  opt-in icon reaction and falls back when the helper or protocol is unavailable.
- Add an opt-in **Settings → General → Minimize reaction** with **Slow bounce**
  and **Lateral ripple**. When a window minimizes, the dock reacts on the icon of
  its application, using KDE's window model so multiple windows keep one icon;
  reduced motion disables the reaction. The profile schema advances to version 17.
- Add a **Menu → Right-click menu text shadow** switch, on by default, for the
  dock's right-click menu only. Turn it off for readers who find the doubled edge
  harder to read. The fullscreen menu, folder and recent containers and Fan rows
  keep the 0.25 shadow independently.
- Scroll overflowing fullscreen-menu labels on pointer or keyboard selection,
  matching the popup entries.
- Close the fullscreen menu with Escape from the search field or a selected
  tile.
- Add a configurable global shortcut for the fullscreen menu. It is empty by
  default and opens on the pointer screen when allowed, then on the last used,
  selected or primary screen.
- Allow hiding the fullscreen-menu close button. Right stays the default, and
  Escape, the backdrop and the dock button still close the menu.
- Right-click the PunchiMenu icon in the dock for a balloon list of installed
  applications, with Remove from Dock, Show PunchiMenu and Configure PunchiDock
  at the bottom. The balloon sizes to its content under the shared 24 grid-unit
  cap, and long names use the label carousel. **Show menu button** in Settings →
  Menu restores a removed icon; the global shortcut and IPC commands still open
  the menu.

### Changed

- Simplify `PunchiColorModeControl` in **Settings → Panel → Clock & Dashboard**
  by removing the redundant color preset dropdown next to the clickable
  circular swatch, keeping a compact clear-color button for power-profile rows
  and a subtle hex readout for the custom equalizer color.
- Stabilize `folder_container`'s fan emphasis test, isolate `XDG_CONFIG_DIRS`
  in `run-isolated.py`, wrap the private-bus C++ tests with `run-isolated.py`,
  add `folder_container` to the nightly stability workflow, narrow CI
  `paths-ignore` so icon assets trigger builds, log version-dependent unemitted
  entries in `validate-qml.py`, and detect `build/dev` and `build/build-*`
  registrations in `scripts-user/start.sh`.
- Observe every editable settings key in both `PunchiSettingsStore` and
  `PunchiSettingsEditService` (103/103 keys, closing 17 missing persistence
  handlers and 77 missing live-sync handlers), backed by the new
  `settings_persistence_contract` check.
- Keep the **Clock Balloon** height uniform across all four tabs by anchoring
  `tabViewport.implicitHeight` to `dashboardTab` (**Resumen**) with quiet
  per-tab overflow `Flickable` fallbacks, and compact **Media** / **PunchiSound**
  vertically (`minimumTrackHeight: 84`, `playPause` `gridUnit * 2.0`, spectrum slot
  `gridUnit * 1.55`, tighter metadata spacing) with shared slider heights.
  The history graph and equalizer use spare vertical space. Switching
  PunchiSound off keeps the saved curve and controls visible in muted colors.
  The system volume and mute controls remain available.
- Schedule the existing idle heap trim after the Settings view unloads so
  closing Settings releases freed pages on the same lifecycle as the menu and
  top panel.
- Make screen brightness, keyboard brightness, and Night Light D-Bus queries
  asynchronous with explicit timeouts and `NoAutoStart` so slow services do not
  block the UI thread; make light/dark theme switching non-blocking with error
  handling and a timeout; and replace cross-thread `QPointer` captures in the
  printer and camera workers with explicit lifetime flags.
- Replace the Notifications **Clear all** text button with an icon-only broom
  (`edit-clear-all-symbolic`) and tooltip, add a brightness OSD eye toggle
  using PowerDevil's `SuppressIndicator` flag for adjustments made from Punchi
  (`topBarBrightnessOsdVisible`), pause floating notification popups while any
  top-bar popup is open, wire top-panel middle-click mute on Volume, make the
  Volume row's left icon the single clickable mute button, and show dynamic
  headphone/headset icons from PipeWire `device.form-factor` /
  `device.icon-name` (`PunchiAudioAdapter`, `PunchiAudioControlService`).
- Match KDE Plasma notification expiration and click behavior, and keep the
  Design B **Notifications** scroll inside the notification list only
  (`notificationfallbackserver.{h,cpp}`, `PunchiTopBarServices`,
  `PunchiTopBar`, `PunchiTopBarHost`, `PunchiTopBarView`,
  `PunchiTopBarControlsCard`, `tests/notification_fallback_test.py`):
  Keep `resident` or non-`transient` actionable notifications alive in
  history after their floating popup times out (matching Plasma's
  `Globals.qml`), evicting the oldest expired-but-retained entries first
  when hitting the 32-item / 256 KiB cap and freeing them on dismiss or clear.
  Focus open windows with non-minimizing `WindowActivation::requestFocus()`
  and fall back to launching the validated installed `.desktop` entry via the
  visible top-bar `applicationLauncher` when no window is open (mapping
  `org.kde.discover.notifier` to `org.kde.discover.desktop`); show the
  centered OSD only when neither focus nor launch succeeds.
  Close the Control centre (Design B) and history popup when a notification
  activates or launches an application.
  Bound `notificationsMaxListHeight` to the remaining vertical height below
  the fixed controls in Design B and keep the outer scrollbar hidden so only
  the Notifications list scrolls.
- Move window-preview controls (**Window previews**, **Show side arrows**, and
  the scroll hint) into their own **Window thumbnails** card in
  **Settings → Dock** (`PunchiDockWindowPreviewsSettings`,
  `PunchiDockAppearanceSettings`, `PunchiDockSettingsPage`), matching the
  **Recent applications** section layout.
- Wait for the real backend reply when clicking **Media → Focus**, use a
  non-minimizing `WindowActivation::requestFocus()` request, and try the
  normalized player name once if the MPRIS `desktopEntry` returns `not-found`
  or `rejected` (`windowactivation.h`, `windowactivation.cpp`,
  `PunchiTopBarServices`, `PunchiTopBar`).
- Stretch the Fan out of its dock icon when it opens and fold it back when it
  closes. Folder rows leave and enter the icon itself, which shows an open folder
  while its container is open. The old opening could not be seen: it ran before
  the folder was listed.
- Redesign Control centre Design **B · Notifications** (replacing the beta
  side-by-side **B · Split** Media demo): keep one unified vertical card with
  the shared `PunchiNotificationHistoryContent` list embedded below the sliders,
  hide Media (MPRIS) and the standalone top-bar bell in Design B while showing
  the unread badge on the Control centre trigger, open KDE's `kcm_notifications`
  from the Notifications header, show an explicit **Show notifications here**
  action (enabling both fallback and history flags) when not yet enabled in
  Punchi, show a plain-language hint without a button while KDE Plasma is still
  showing notifications, persist direct changes to `controlCenterPinnedApps`,
  `notificationFallbackEnabled`, `notificationFallbackHistoryEnabled`,
  `topBarShowBatteryPercentage`, `topBarWeatherUnit`, and
  `topBarWeatherLocation` in `PunchiSettingsStore`, place **Automatic** Media
  symmetrically (inside Control centre in Design A, on the top panel in Design
  B), and update the Settings preview (`PunchiControlCenterGeometry.js`,
  `PunchiControlCenterDesignPreview`, `PunchiControlCenterSettingsCard`,
  `PunchiNotificationHistoryContent`, `PunchiPanelEntries`,
  `PunchiTopBarControlsCard`, `PunchiTopBarView`, `PunchiTopBar`,
  `PunchiSettingsStore`).
- Replace immediate removal on right-click or Menu key for Control centre
  quick-launch app tiles with the shared native application context menu
  (`PunchiPopupAppContext`, `PunchiMenuAppContext`,
  `PunchiApplicationContextService`), adding an explicit **Remove from Control
  centre** action while keeping **Pin to Dock** / **Unpin from Dock** distinct.
- Replace the Control centre **Keep open** text button with an icon-only pin
  toggle and add a **Control centre settings** gear beside it that opens
  **Settings → Panel → Control centre** directly (`PunchiTopBarView`,
  `PunchiTopBar`, `PunchiTopBarHost`, `PunchiPanelSettings`,
  `PunchiSettingsView`, `PunchiSettingsWindow`, `shell.qml`).
- Accept files dragged onto the dock: an application that opens their type
  receives them, Trash moves them to the trash, and a folder container moves
  them (same filesystem) or copies them (across filesystems) without
  overwriting. Items that cannot take the files dim, the target item is
  highlighted, holding over a running application raises its window, failures
  show a brief centered notice, and a file dragged to the edge reveals a hidden
  dock.
- Drag files out of a folder container, in every presentation, to another
  application, the desktop or another dock item.
- Exclude nested external Git checkouts from local `foundation_test.py` link
  checks while continuing to check repository-owned documents, and align the
  documented `session` test list (including `energy_runtime`) and localization
  extraction note (`docs-public/development.md`, `scripts-dev/ci-headless.sh`,
  `.agents/skills/localization/SKILL.md`).
- Emit only app-icon payloads referenced by the final application snapshot so
  closing a window with a distinct pixmap never leaves its sibling's token
  unsent (`snapshot.h`), and replace the periodic `sleep 0.2` instance-lock
  watcher in `scripts-user/start.sh` with blocking `os.pidfd_open` polling
  keeping the Bash fallback when unavailable.
- Align the power-profile selector thumb to the active button's rendered
  geometry in LTR and RTL, prioritize the active profile name in compact narrow
  headers with tooltips, fix RTL caption clamping and add a second-row fallback
  for narrow sliders, clean up teardown order in `tst_default_ui_polish.qml`,
  and support coordinated horizontal and vertical wheel/touchpad paging on the
  Control Centre quick-action tile row (`PunchiTopBarPowerProfileCard`,
  `PunchiSettingsScaleControl`, `PunchiControlCenterTiles`).
- Record in-flight KWin minimize effect transitions under an optional `pending`
  map in `owned-settings.json` while keeping `written` at the last confirmed
  disk state, so restoring after an interrupted second selection still recovers
  original keys while preserving unrelated and external edits
  (`KWinMinimizeEffectController`).
- Fail closed on `org.freedesktop.ScreenSaver` handover and owner loss (with
  generation guards and owner-targeted `GetActive` calls) so fallback popups,
  history, and unread counts stay hidden during lock-service transitions, and
  enforce D-Bus caller ownership on `UnInhibit` (`NotificationFallbackServer`).
- Use a compact height with breathing room above non-first category headings
  in **Punchi Menu** instead of reserving a full application row height, and
  fix `openContextForCurrent()` row-index lookup (`PunchiMenuSections`).
- Split dock-only controls (appearance, recent applications, and screen/desktop
  placement) into a new **Dock** category in Settings while keeping **Startup**,
  **System updates** (`Show available system updates`, preserving the existing
  sources subtitle), and **Animations** under **General**, and rename the
  window title to **Punchi Dock Quickshell — Settings** (`PunchiSettingsView`,
  `PunchiDockSettingsPage`, `PunchiDockUpdatesSettings`).
- Highlight the Control Centre Do Not Disturb absence warning triangle in
  theme `negativeTextColor` and make it open the DND detail balloon without
  changing the bell toggle, displaying plain-language copy with direct
  **Turn on here** (explicitly enabling `notificationFallbackEnabled`) and
  **KDE settings** buttons (`PunchiControlCenterTiles`,
  `PunchiTopBarDoNotDisturbControl`).
- Show fallback notification action buttons cleanly from nested
  `QVariantList` entries, trigger `"default"` on clicking the popup body
  without duplicating named buttons (e.g. `Show`), and validate/normalize
  allowlisted local `appIcon` paths to `file://` URLs with full-color
  rendering (`NotificationFallbackServer`, `PunchiNotificationPopupStack`).
- Retry a transiently skipped `afterOpen` or `startup` folder once when the
  user explicitly opens it again (`FolderPrefetch::noteOpened`), recovering
  eligible restored paths without background polling or changing `Never` mode.
- Release retained folder rows when closing a container whose `keepRows` is
  `false` (`Never` mode, subfolders, or skipped roots) and when switching
  `keepRows` off while closed (`FolderContents`), leaving `afterOpen` and
  `startup` reuse intact.
- Skip measuring `listNaturalWidth` when a folder container is in Grid or Fan
  view and stop early once the resting label cap and chevron visibility are
  settled (`PunchiFolderContainerContent`), cutting synthetic 1,001-entry Grid
  opening from ~11.8 s to ~1.5 s in headless tests.
- Evict retired window pixmap tokens before admitting replacements at the
  128-icon cap by publishing the snapshot ahead of new `app-icon` payloads
  and coalescing icon source refreshes (`RunningApplications`,
  `punchi-window-state`), keeping all 128 active icons resolved across
  rotations and shared-token closures without adding a second image cache.
- Render bounded embedded window pixmap icons in the dock for third-party
  running applications that expose no theme icon name or matching `.desktop`
  entry (`encodeAppIconPng`, `punchi-app-icon` image provider reusing
  `ThumbnailImageProvider`, `RunningApplications.iconSource`, and
  `PunchiDockTile` `Image` fallback), preserving user overrides, theme icons
  and the `application-x-executable` fallback.
- Use monochrome theme-tinted symbolic icons for built-in rows in the
  Punchi Menu application context menu (`PunchiMenuAppContext`, opt-in
  `iconIsMask` on `PunchiPopupActionRow`), keeping full-color icons for
  recent files, places, `.desktop` actions and the bottom dock context
  menu, and switch directly to another application's context menu on a
  single right-click (`secondaryClickOutside`, `requestContextAt`).
- Clarify the **Keep in memory** folder selector labels in **Settings → Dock
  items** (`Never (lowest RAM)`, `After first opening (balanced)`, `From startup
  (more RAM)`).
- Scroll the dock item details inside their card: a folder's controls no
  longer paint over the settings footer, and a pane stacked under the item
  list no longer squeezes that list to nothing.
- Reuse rows when reopening a folder whose background listing is ready.
  If the folder disappears, discard the stale rows, report the error and
  free its slot for the next eligible folder.
- Create the moving copy of an entry label on its first animated reveal.
  Long names stay readable when motion preferences change during focus.
- Reduce the number of rows created by hidden folder views when opening a
  folder in Grid, List, Detail or Fan mode.
- Let each pinned folder choose **Never** (default), **After first opening**
  or **From startup** in Settings → Dock items. Background listings share
  a limit of four roots and 5,000 entries including hidden files. Each
  shortcut remembers its own opening even when two point to the same folder.
- Style fallback notification popups with `PunchiBalloonSurface` (solid
  `Kirigami.Theme.Window` background, matching border contrast, negative border
  for critical urgency, and top speech tail on the leading popup aligned below
  the top panel).
- Observe `org.freedesktop.Notifications` passively and asynchronously in
  `NotificationStateControl` (`GetNameOwner` and `Properties.Get` targeting the
  confirmed unique owner with `setAutoStartService(false)`, generation guards,
  and a single cancellable absence-settling deadline), separating `ownerState`
  (`unknown`, `checking`, `present`, `absent`, `bus-error`) and
  `absenceSettled` without polling or claiming notification ownership.
- Separate manual Do Not Disturb preference from confirmed effective inhibition
  on the Control Centre tile (`PunchiDoNotDisturbService`,
  `PunchiControlCenterTiles`): `Accessible.checked` reflects the saved
  preference, theme accent appears only when both match as active, a single
  static status mark distinguishes external inhibition, checking, unknown
  status, and confirmed absence, and hover/keyboard tooltips match the
  accessible description.
- Detect folder entry MIME types lazily in `FolderContents`
  (`setDelayedMimeTypes`), so opening a large folder container lists it without
  reading every file's content first.
- Display theme-tinted symbolic icons inside a shared fixed-width leading slot
  for all 15 built-in rows in **Settings → Panel → System tray → System
  indicators** (`PunchiSettingsSegmentedSelector`,
  `PunchiSystemTraySettingsCard`), preserving full-color icons for third-party
  tray applications.
- Let APT select the PlasmaActivities runtime library on Debian and Ubuntu.
  The detailed setup report shows the dependency detected for this system.
  Adapted from Juan Pavon's contribution in PR #268 (`b97c2cf`).
- Center `PunchiTopBarWeatherPicker` adaptively over the Clock Balloon
  Dashboard above a theme-aware flat translucent scrim (no offscreen blur),
  switch its surface to a single-pass `Kirigami.ShadowedRectangle`, add an
  explicit header close button, and keep header/search/footer pinned so only
  the results list scrolls.
- Extract the Clock Balloon Dashboard weather location search into an on-demand
  anchored drop-down (`PunchiTopBarWeatherPicker`) hosted in a non-sizing
  balloon overlay (`PunchiTopBarClockBalloon`, `PunchiTopBarView`,
  `PunchiTopBarPopup`): keeps Dashboard and popup geometry stable across narrow
  and wide layouts, wraps full city names with distinct `admin1 · country`
  subtitles, reuses `PunchiBusyIndicator` during geocoding searches, supports
  two-step Escape dismissal and backdrop no-click-through, and unloads all form
  delegates and timers when dismissed.
- Reorganize **Settings → Panel** (`PunchiPanelSettings`) into four focused
  tabs — **Top panel**, **System tray** (`PunchiSystemTraySettingsCard` +
  `PunchiTopBarTraySettingsCard`), **Control centre**, and **Clock &
  Dashboard** (`PunchiClockSettingsCard` + `PunchiDashboardSettingsCard`) —
  showing live tray application icons alongside each entry and deriving stable
  visibility keys from application titles when Chromium/Electron or AppIndicator
  clients register generic numeric SNI IDs (`chrome_status_icon_*`,
  `appindicator*`).
- Admit KDE's native Discover updates notifier (`org.kde.DiscoverNotifier` and
  its localized-prefix form) into the top-panel tray strip while `Active` or
  `NeedsAttention`, updating its icon and tooltip in place and removing it when
  `Passive` or unregistered while keeping Plasma's watcher and other built-in
  filters intact.
- Unload top-panel windows and providers when the panel is turned off. Keep
  the Punchi menu available and defer memory cleanup until its menu and all
  top-panel popups have closed.
- Redesign the Clock Balloon **Desktops** tab as a horizontal workspace strip
  with window geometry previews, thumbnail-sized Plasma desktop wallpaper
  previews, open/minimized count chips, Plasma-style hover tooltips, an
  interactive per-desktop window list with direct window activation
  (`activate-window`), KWin **Overview** and **Cube** shortcut triggers
  (`org.kde.kglobalaccel`), and a Virtual Desktops KCM launcher
  (`kcm_kwin_virtualdesktops`); also bring MPRIS players to the front on
  Wayland via `activateDesktopWindow`.
- Use monochrome symbolic icons for the top-panel **Peek at Desktop** trigger
  and Control Centre system tiles (`isMask: !tile.isApp` so pinned apps stay
  full-color), add a responsive 3-column Dashboard layout in Clock Balloon with
  radial **System Status** rings and vertical weather summary, bound balloon
  width across narrow, wide, and ultra-wide screens, and keep centered popup
  anchors aligned across output scale/resolution changes.
- Show KWin's configured tiling editor shortcut as keycaps beside the Settings
  button and use KDE's Meta label across shortcut keycaps.
- Tint the whole Dashboard power profile card using the active profile's
  configured color.
- Reduce idle and peak shell memory usage: lazy-load and release top-panel popups
  (`menu`, Control Centre, tray menu, and Clock Balloon) after a short closed
  grace period, gate `PunchiVirtualDesktopAdapter` to the open **Desktops** tab,
  remove redundant 4× MSAA FBO layers on dock window previews (`roundedMask` and
  `content`), cap non-magnifying dock icon decode resolution to `iconSize`,
  compact `ApplicationCatalog` rows from `QVariantMap` maps into a typed struct
  with $O(1)$ `appId` lookup, share `PunchiDistributionInfo` across services,
  and avoid periodic `ps` subprocess forks in the `flock` lock holder of
  `scripts-user/start.sh`.
- Rename the Media balloon raise button from **Open** (`window-new`) to **Focus**
  (`window-focus` with `view-restore` fallback, tooltip `Bring <player> to front`)
  to reflect bringing an already-running MPRIS player window to the front.
- Reorganize the Clock Balloon **Dashboard** tab (`PunchiTopBarClockDashboard`)
  to span the system info card across the full top row (`KERNEL`, `HOST`,
  `COMPOSITOR`, `SHELL` in a 4-column row), remove the duplicate **Desktops**
  card (keeping desktop management in the **Desktops** tab) so the lower
  **Calendar** and right-hand **Telemetry** / **Power profile** / **Weather**
  columns balance cleanly without stretching or empty space, and add a
  contrasting ISO-8601 week column (`Wk`) and weekday header strip to
  `PunchiTopBarCalendar` across both Dashboard and classic Calendar views.
- Extend native GPU telemetry (`SystemTelemetryControl` / `TelemetryParser`)
  to detect GPU vendor (`amd`, `intel`, `nvidia`) from `/sys/class/drm`, read
  AMD/Intel/nouveau `hwmon` temperatures, and lazily query `libnvidia-ml.so.1`
  (NVML) for active proprietary NVIDIA GPUs while skipping suspended `D3cold`
  devices; keep all four rings (`CPU`, `RAM`, `GPU`, `Disk /`) in Performance
  when a GPU sensor is available, show CPU/GPU temperatures in both Dashboard
  and Performance, and tint GPU bars/gauges by vendor (`AMD`, `Intel`, `NVIDIA`).
- Reserve three-digit (`100%`/`000%`) `TextMetrics` label width with right-aligned
  text on the top-bar Clock Well CPU standby pill (`PunchiTopBarClockTrigger`)
  so transitions across 1, 2, and 3 digits never resize the capsule.
- Polish the **Clock Well** and **Dashboard** (`PunchiTopBarClockTrigger`,
  `PunchiTopBarClockDashboard`, `DistributionInfo`): adaptive vertical margin
  and capsule sizing across manual panel heights (`36–96 px`), readable dark/light
  translucent selection contrast (`PunchiTopBarButton`), universal OS/Plasma
  session metadata (`sessionSummary`, `kernelVersion`, `hostName`,
  `compositorLabel`, `shellLabel`), clickable `up <time>` System Monitor pill,
  and a 2×2 host details grid.
- Upgrade passive third-party SNI tray interaction (`SystemTrayHostControl`,
  `TrayParser`, `PunchiTopBarTrayStrip`, `PunchiTopBarTrayMenuContent`) with
  recursive `com.canonical.dbusmenu` submenus, `AboutToShow` refresh,
  separators, disabled rows, lateral submenu balloons, wheel `Scroll`,
  `ContextMenu` fallback, `OverlayIcon`/`NeedsAttention` awareness, and clean
  focus-borderless tray buttons.
- Upgrade **MPRIS** controls in the Clock Balloon **Media** tab
  (`PunchiTopBarClockMedia`, `PunchiMprisAdapter`, `PunchiMediaControlService`)
  and PipeWire visualizer (`PipeWireAudioBackend`, `PunchiTopBarSettingsCard`):
  add active player chip with multi-player switching, capability-gated **Open**
  trigger (`canRaise` + Wayland desktop-entry fallback), capability-gated
  **Shuffle** and 3-state **Repeat** (**None** / **Track** / **Playlist**),
  `trackAlbum` metadata, `4×15 px` scrubber handle with `6 px` clearance,
  `topBarClockMediaSpectrumEnabled` opt-out toggle, `PW_KEY_APP_NAME` stream
  attribution, and clarifying settings notices for the passive output monitor.
- Unify the **Wi-Fi** passphrase card and expand the **Bluetooth** detail view
  (`PunchiTopBarConnectivityDetail`, `WifiConnector`,
  `PunchiNetworkControlService`, `PunchiBluetoothControlService`): single
  integrated card with embedded show/hide toggle, length hint/counter,
  **Auto-connect** (`autoconnect`), **Authenticating…** state, preserved
  passphrase + reduced-motion-safe error shake, and active-card **Disconnect**;
  plus Bluetooth header search/discovery/pair-wizard/settings actions, adapter
  power `Switch`, sorted device list with icons and battery %, and inline
  **Disconnect** / **Connect** / **Forget** / **Pair & Connect** controls.
- Group **Brightness and Color** (`PunchiTopBarBrightnessDetail`) into clean
  cards with a multi-display **Sync** toggle, a header **Display configuration**
  button (`kcm_kscreen`), and a semantic `neutralTextColor` Night Light card
  featuring a warm gradient slider, **Schedule** / **Always On** / **Pause** mode
  controls (`Mode = DarkLight | Constant` and KWin inhibition), and an expanded
  Night Light settings button (`kcm_nightlight`).
- Convert Control Centre quick tiles and `+` placeholder slots to clean
  icon-only cards with centered high-resolution icons and hover tooltips (`Add`
  on placeholders) replacing inline labels.
- Switch the traveling MPRIS progress wave (`PunchiTopBarMediaProgressTrack`)
  to Qt Quick Shapes' analytical `Shape.CurveRenderer` over cubic Bézier paths
  so curved progress segments render smoothly without custom shaders or MSAA
  layers.
- Replace the **Panel height** and **Icon size** `SpinBox` controls in
  **Dock settings → Panel → Top panel** with safe-range sliders displaying
  **Minimum**, **Recommended**, and **Maximum** markers alongside live pixel
  readouts.
- Upgrade Control Centre quick tiles with theme-colored icons, `+` / **Add**
  placeholder tiles filling remaining page slots toward future configuration,
  and elastic mouse-wheel page switching.
- Share `PunchiVerticalScrollBar` across scrollable top-bar connectivity,
  audio, entry, and Control Centre containers so right-aligned row status
  labels and switches never overlap the vertical scrollbar track.
- Show consistent `Qt.PointingHandCursor` hover cursors on enabled
  interactive top-panel, Control Centre, and detail popup controls via a shared
  non-stealing `PunchiPointerCursor` handler, keeping `Qt.ArrowCursor` on
  disabled controls.
- Split the Panel settings category into **Top panel** and **Control centre**
  tabs, grouping Top panel bar/clock/menu/placement controls separately from
  Control centre layout, sizing, and entry visibility settings.
- Respect `Kirigami.Units.toolTipDelay` on top-panel indicator tooltips and
  cancel them whenever any Punchi popup is open or closing.
- Arrange Control Centre shortcuts in a compact row of rectangular tiles with
  accessible paging as space requires. Show the removable-drive count and add
  optional region screenshot and recording actions through KDE Spectacle.
- Redesign the shared Wi-Fi detail (`Networks`) with a compact header,
  confirmed radio switch and status subtitle, collapsible live search that
  restores focus on dismiss, a distinct connected network card preserved while
  filtering, and a filtered **Available** list with explicit off, missing
  adapter, hardware-blocked, scanning, empty, and no-match states.
- Deduplicate PowerDevil manual inhibition notices in **Power and battery** by
  matching Punchi's paired sleep and screen-lock leases via verified caller
  ownership instead of translated English reason strings, reading PowerDevil's
  `what`/`who`/`why`/`active` fields directly and distinguishing sleep from
  screen-lock external warnings.
- Improve fullscreen menu search and session controls contrast in dark themes
  and hardcoded-fill icon themes (such as `Reversal`) by enabling `isMask`
  tinting on monochrome glyphs and giving the search/session capsules an
  elevated theme-tinted surface with a subtle resting outline.
- Show single-window dock previews when the launcher ID includes a
  `.desktop` suffix, matching the window backend's capture results.
- Allow static single-window preview capture for minimized windows while
  keeping capture-excluded windows blocked, and run `ScreenShot2` capture off
  the `punchi-window-state` main event loop.
- Reopen a closing single-window dock preview when the pointer returns
  (with proportional duration and full-progress state guard), close cleanly
  when leaving into empty dock padding, keep the Wayland input mask and
  magnification wave aligned across preview animation, and accept clicks once
  the thumbnail is visible.
- Document local Klipper access and clipboard privacy.
- Replace per-entry **Panel entries** `ComboBox` rows with a responsive
  segmented selector (`PunchiSettingsSegmentedSelector`), add an inline notice
  while **Show all** is active, and upgrade the **Design** preview to a live
  Kirigami schematic (`PunchiControlCenterDesignPreview`).
- Render compact Punchi menu shortcut hints as discrete Breeze-themed keycap
  pills joined by `+` (`PunchiShortcutTokens.js`, `PunchiTopBarMenuRow.qml`)
  using symbolic icons for `Meta`/`Sleep` and compact key labels.
- Expand **Brightness and Color** with per-display sliders, PowerDevil keyboard
  backlight control (`KeyboardBrightnessControl`), KWin Night Light status,
  pause/resume and `kcm_nightlight` launch, plus an extra **Dark mode**
  LookAndFeel toggle (`ThemeModeControl`, `kcm_lookandfeel`) in the Control Centre.
- Show `system-suspend-inhibited-symbolic` on the Power and battery panel
  indicator and detail switch row whenever manual sleep and screen-locking
  inhibition is active, including on battery-equipped laptops.
- Display passive, right-aligned KDE global shortcut hints in the top-panel
  compact Punchi menu via read-only `KGlobalAccel` lookup (`GlobalShortcutHints`,
  `PunchiGlobalShortcutHintsAdapter`), keeping unassigned hints hidden and row
  labels elided.
- Streamline the top-panel compact Punchi menu by removing the redundant
  available-updates and Applications rows, moving **Dock Settings…** below
  **System Monitor…**, and showing an elided **Log Out &lt;user&gt;…** label
  from `PunchiUserProfile`.
- Connect a KDE PowerDevil and UPower energy/battery adapter and service model
  (`EnergyControl`, `InhibitionLease`, `PunchiEnergyAdapter`, `PunchiEnergyService`)
  exposing announced profile labels, battery state/health, charge thresholds,
  lid-policy status, read-back-confirmed profile writes and dual Punchi-owned
  sleep/screen-lock inhibition leases.
- Match Plasma's `klipper-symbolic` clipboard indicator, preserving native glyph
  margins and palette recoloring without changing the shared panel icon size.
- Enforce shared motion profiles across production QML/JavaScript while retaining
  the exact native easing envelopes and elastic parameters of existing references.
- Consolidate motion guidance into two skill entry points, remove recursive catalog
  dependencies and enforce reproducible instruction-context budgets.
- Correct tray-style panel placement: Always show creates panel indicators,
  centre-only keeps functions accessible, per-entry balloons share providers,
  and adaptive tiles replace Utilities navigation.
- Launch the startup lock holder with Bash independently of the login shell,
  and distinguish lock contention from startup lock failures.
- Name a missing KDE QML module and its package before Quickshell loads, and
  keep the dock running without its session actions when the module is absent
  instead of failing the whole configuration. The dependency check reports the
  modules as well, not only the packages that should provide them.
- Separate the QML modules the shell cannot draw without from the optional ones:
  a missing Kirigami, Kirigami Addons, QQC2 Desktop Style or KSvg module refuses
  before Quickshell loads, while a missing session module only warns and starts.
- Offer to reinstall the package that provides a missing KDE QML module when the
  package itself is already installed, instead of ending the check with nothing
  to install.
- Treat the session QML module as a Plasma version gap instead of a broken
  package: `org.kde.kworkspace` first ships with `plasma-workspace` 6.8.3, so
  the dependency check names that release, does not fail for it, and install and
  startup continue without the session controls. A truly required QML module
  still fails the check.
- Open the top-panel **Quick controls** card from its trigger with the compact
  Punchi Menu search's elastic easing, a short fade and a quicker close that
  finishes before the card hides. Reduced motion keeps both transitions instant; the
  Punchi menu, calendar and other popups keep their existing presentation.
- Default **Menu → Dock over the menu** to off, so the fullscreen menu covers
  the dock with its blurred backdrop on a fresh profile. The switch still opts
  the dock back in over the menu, and a profile that already saved a choice
  keeps it.
- Preview the dock icon size and magnification live while the settings window is
  open. The pending values reach the dock without **Apply** but never enter the
  profile; **Apply/Accept** commits them and **Close/Escape** restores the saved
  appearance. Hover the dock to check the pending zoom.
- Give the dock's auto-hide and dodge-windows entry a small elastic settle:
  the dock slides in slightly slower than the close (`OutBack`, `1.35`
  overshoot) with an edge-anchored scale and smooth opacity fade, while the
  close keeps the brisk drawer curve and the input mask stays bounded. Reduced
  motion keeps the instant final state.
- Default the **Menu → Right-click menu text shadow** to off for fresh profiles.
  The text-colored doubled edge made the 10 pt dock-menu labels read as blurred;
  the sharper default covers both the dock-background and application context
  menus. Existing profiles keep their explicit saved choice, and the fullscreen
  menu, containers and Fan rows keep their own shadow.
- Add a **Panel** settings category below Menu and move **Show top panel** from
  General into it, keeping the same draft and persistence behavior.
- Reorganize the top-panel quick controls into compact groups: Wi-Fi, Bluetooth
  and Do Not Disturb at the top; brightness and volume as bands; media and
  removable storage only when their providers have content. KDE settings links
  move beside the control they configure instead of a shared footer.
- Release the settings view one second after the window closes, once pending
  focus and layout callbacks have settled. Reopening within that second keeps
  the view; after it, the settings pages are destroyed instead of staying
  resident for the rest of the session.
- Create each fullscreen menu window only when its screen opens the menu, keep
  it through the closing fade and release it afterwards. An isolated one-screen
  measurement dropped startup PSS from about 180 MB to 177 MB; opening and
  closing the menu kept the same footprint.
- Create the dock context, folder and recent popups on first use through
  Quickshell's `LazyLoader`, so a dock that never opens them does not keep their
  content trees at startup. An isolated one-screen measurement dropped startup
  PSS from about 201 MB to 183 MB; the popups stay loaded after the first use.
- Release the fullscreen menu's catalogue search index and row model when the
  menu is unmapped, so a closed menu no longer keeps its delegates alive. An
  isolated one-screen measurement dropped PSS by about 11 MB while closed, open
  and after close, and three open/close cycles did not grow.
- Load the settings view on the first open instead of at shell startup, so a
  session that never opens settings does not keep every page alive. An isolated
  two-screen measurement dropped PSS from about 298 MB to 267 MB; the view stays
  loaded after the first open.
- Adopt a shared strong ease-out curve for the fullscreen menu, the popup family
  and the auto-hide slide, so these surfaces settle into place instead of
  marching and the dock leaves immediately instead of hanging before it snaps.
  The menu and its backdrop now share one open and one close duration, and hover
  fills use a gentler ease. The curve set lives in `config/PunchiMotion.js`; the
  dock wave and the two-hop bounce keep their current profile.
- Open the folder and recent-container view choices as submenus with a **Back to
  menu** row, and restore the Remastered icons for the view and sort rows.
- Apply the 0.25 theme-aware text shadow to the fullscreen-menu distribution
  name, matching the application labels.
- Fit the fullscreen menu to the seven-column, five-row reference with a
  proportional scale: rectangular cells, a square hover and selection card
  inside each cell, whole rows and centred margins so no tile is clipped.
  Application icons keep the reference size and category headings use one row.
- Set fullscreen-menu labels to 14 px with the same 0.25 theme-aware text shadow
  as the popup entries.

### Fixed

- Hide the redundant **Back to menu** row and separator in the top-bar
  **Punchi** menu's side-by-side **Recent files** submenu (keeping keyboard
  `Left`/`Right`/`Esc` and narrow single-panel drill-down), use
  `view-group-symbolic` for folder **Sort by → Type** instead of the
  full-color `application-x-executable` MIME icon, and title the dock context
  submenu header with the active submenu name above a separator.

- Reserve a fixed metadata block height in **Dashboard → Media** (one line each
  for track title, artist, and album, with a hover tooltip when a long title
  truncates, plus a fixed chip row height) so card height and transport button
  positions never shift between short and long MPRIS metadata and the player
  chip never clips at the top.

- Keep **Dashboard → Media** stable across idle, paused, and playing states:
  preserve `sideArtwork` geometry when no MPRIS player is open, center
  transport controls cleanly with full-width spacers, reserve flat baseline
  spectrum and disabled `0:00` scrubber height so PunchiSound never jumps
  vertically, improve disabled Play button contrast, and repaint
  `PunchiTopBarEqCurve` gradients reliably on theme/visibility changes.

- Keep the PipeWire route connected when switching PunchiSound modes or
  toggling Sound mode. Align EQ and enhanced audio and blend over 40 ms.

- Limit the native EQ preset dropdown to five visible rows and enable
  scrolling while keeping the bands visible, including on KDE Union.

- Prevent periodic audio dropouts in PunchiSound by retaining captured PipeWire
  buffers until playback consumes them. Check stereo continuity at the final
  virtual sink. Show confirmed preamp attenuation during playback, keep the
  peak indicator stable during same-mode adjustments, and move audio warnings
  to the lower right with independent screen-lock monitoring.

- Center the four Clock Balloon tab labels (`Dashboard`, `Performance`, `Media`,
  `Desktops`) geometrically with equal-width segments in
  `PunchiTopBarClockBalloon` so Breeze/Qt Quick Controls styling never leaves
  them flush-left.
- Keep automatic background tray apps such as Spotify in the accordion with
  active apps, preserving explicit pin and hide choices.

- Stop the previous equalizer before switching playback devices, verify stereo
  attenuation before applying boosts, and resume after external equalizers exit.
  Reject dummy outputs and prevent unsaved activation beyond 32 device profiles.

- Prevent a crash when windows change order while Punchi Radial is open.
  Keep sectors in their correct positions on later pages and show a pointing
  hand over clickable sectors and fallback rows.
- Guard **Punchi Radial** close actions against missing window IDs and
  replacement windows between press and release. Skip metadata updates after
  the page is destroyed.
- Check the bundled Radial UI against its versioned file list during installation
  and activation. Applying the setting no longer starts a blocking QML linter.
- Preserve the recovery helper and retry failed KWin reconfiguration requests
  during uninstall, even after the previous layout was written to disk.
- Prevent repeated hover attempts when a grouped window preview cannot fit.

- Fix the dock losing every running window once it held about 25 icons: their
  positions went to the window helper in one message, which outgrew the helper's
  2048-byte limit and made it exit. Only changed positions of open applications
  are sent now, in bounded messages, and one invisible surface per screen
  replaces the one per icon.
- Fix windows minimizing away from their icon on a left or right dock. The
  positions ignored the top panel and the edge distance, and KWin's Magic Lamp
  folded the window up or down instead of sideways. A bottom dock now counts its
  edge distance too.
- Restart the window helper when it exits unexpectedly or sends invalid data, up
  to five times in a row, and log the reason. A missing executable during an
  update counts toward the same retry limit.
- Release disconnected outputs, resend icon positions on orientation changes
  and keep the current marker buffer if its replacement fails.
- Keep minimize geometry targets published while an eligible dock is hidden by
  auto-hide, Dodge Windows, or a covering menu, projecting settled hidden icons
  onto the matching display edge (clipping scrolled vertical tiles first) and
  withdrawing only the former owner when disabled, excluded, reassigned, or
  destroyed.
- Configure user setup builds with `-DBUILD_TESTING=OFF` so `setup.sh` builds
  only runtime artifacts instead of the C++ test suite.
- Resolve notification and window-activation `desktop-entry` hints through
  `IdentityCache` with case-insensitive matching so apps reporting short or
  differently-cased IDs focus their open window reliably, and reword the
  notification fallback OSD to **No open window found for %1.** / **No open
  window found.** (`activationdecision.cpp`, `PunchiTopBarNotificationOsd`).
- Fix the **Keyboard layout**, **Camera**, **KDE Connect**, **Plasma Vault** and
  **Printers** balloons, which showed no entries because their services rejected
  the lists from the native adapters.
- Fix multi-window dock carousel (`A16`) bugs found in live testing and audit:
  avoid premature empty `previewGroupChanged()` emissions on hover, render
  explicit `Kirigami.Icon` arrow glyphs under the `org.kde.desktop` style, fit
  each preview's solid backing, border, and rounded mask to the painted capture
  (including during slides and loading placeholders), bind press/release window
  identity to prevent closing or activating a sibling after removal, resolve
  single-eligible-window groups without looping, recover `2 -> 1` and `1 -> 2`
  transitions, enforce minimum carousel bounds in width-only mode, preserve
  multi-step wheel bursts, cancel pending group/thumbnail requests completely,
  add carousel keyboard navigation, soften carousel slide motion (`drawer`
  curve, ~280 ms scaled with theme, 8 px slide gap, waiting for the incoming
  live frame before sliding to eliminate blank flashes), and expose **Show side
  arrows** under
  **Settings → Dock → Window previews** (`PunchiDockWindowPreview`,
  `PunchiDockView`, `PunchiDockAppearanceSettings`, `PunchiWindowPreviewGeometry.js`,
  `PunchiPaging.js`, `RunningApplications`).
- Keep replaced fallback notifications at their existing position and unread
  state in history, preserve scroll position across edits and deletions via an
  incremental `ListModel`, derive popup body visibility from data instead of
  child visibility, and clamp/scroll long or numerous popup action buttons with
  plain-text elision and tooltips (`NotificationFallbackServer`,
  `PunchiNotificationHistoryContent`, `PunchiNotificationPopupCard`,
  `PunchiBalloonTooltip`).
- Keep Punchi Menu on the Wayland Top layer (`PunchiPanelLayers.menuUsesTop`)
  so Overlay surfaces such as Spectacle capture controls, notification popups
  and the key-lock OSD render above it, close Punchi Menu automatically when a
  normal managed window activates (`activeWindowToken`, covering `Alt+Tab` and
  Spectacle's editor window), when showing the desktop (`Meta+D`) or when
  switching virtual desktops, fix `Up`/`Down` arrow navigation inside the
  application context menu (`ScrollView` `Keys.BeforeItem`), and add an opt-in
  **Ignore menu shortcut in fullscreen** switch in **Settings → Menu**
  (`menuIgnoreShortcutInFullscreen`, default `false`) that suppresses only
  opening Punchi Menu via its shortcut when a fullscreen window covers the
  target screen (`PunchiMenuShortcutService`).
- Keep the folder grid without a current cell while its listing loads, so the
  rows arriving before the location cell no longer carry the current index to
  the last row and make the grid build every entry on each opening.
- Fix the fallback notification server releasing and unregistering
  `/org/freedesktop/Notifications` when `NotificationStateControl` reported
  `ownerState="present"` for our own D-Bus connection (`onServiceOwnerChanged`
  now distinguishes foreign owners via `m_bus.baseService()`, with a wired
  regression test in `notification_fallback`).
- Fix top-panel popups (Wi-Fi and the other indicators, tray menus, quick
  controls, calendar) reopening when their own trigger was clicked again: a
  press on the trigger no longer closes the card ahead of the click, so the
  second click closes it. A press anywhere else still closes it.
- Fix the power profile buttons in the battery balloon clipping and spilling
  their labels: they stay in one row only while every icon and label fits whole
  and otherwise stack as full-width buttons.
- Fix Control Centre pinned quick-launch app tiles and **Settings → Panel →
  Control centre** chips resolving icons and display names by exact `desktopId`
  (`DockItemCatalog::applicationByDesktopId`) instead of dock-item `appId`,
  preserving full-color icons, labels, and tooltips for both discovered and
  preset desktop entries.
- Restore previously enabled radios after turning the panel off and on during
  Airplane Mode, and keep the previous radio state available for retry when a
  restore request is rejected.
- Keep Fedora 45 CI compatible with Qt 6.12 by resolving QML type and binding
  diagnostics and synchronizing the offscreen native edge handoff test.
- Keep Do Not Disturb in Control Centre and add an independent panel bell
  that opens the native Plasma history when its widget has a configured
  activation shortcut.
- Keep a direct Power and battery indicator in the panel whenever the
  system exposes power controls or batteries.
- Restore top-panel hover balloons, use the KDE Peek at Desktop icon and
  state label, and remove the Clipboard shortcut from Control Centre.
- Keep animated third-party tray buttons stable across icon updates, preserve
  elapsed-time tooltips and click handling for recording indicators, and skip
  tray balloons when the app exports no enabled actions.
- Fix UDisks2 `ObjectManager.GetManagedObjects` (`a{oa{sa{sv}}}`) D-Bus
  demarshaling and NUL-terminated `MountPoints`/`PreferredDevice` byte arrays
  in `PunchiStorage` so removable USB drives and mount actions populate in
  Control Centre.
- Keep pinned **Control Centre** action tiles (`dnd`, `storage`, `clipboard`,
  `energy`) anchored when active indicators appear on the top bar, add shared
  speech-balloon tooltips (`PunchiBalloonTooltip` backed by
  `PunchiBalloonSurface`) across Control Centre and Top Panel controls, use the
  monochrome native `device-notifier-symbolic` icon with device-count badge and
  an inline fixed-height scrollable **USB storage drawer** (`PunchiTopBarStorageDrawer`)
  in Control Centre that displaces lower controls out of the viewport, and
  extend **Removable storage** (`StorageControl`, `PunchiStorageAdapter`,
  `PunchiTopBarStorageControl`) with `ConnectionBus: usb` discovery, live
  `QStorageInfo` mounted capacity bars, hotplug top-bar balloon auto-open,
  readable unlabelled partition fallbacks, per-volume **Mount and open**
  (`KIO::OpenUrlJob`), **Mount**, **Open**, and **Unmount** controls, and panel
  status summaries.
- Prevent vertical scrollbars in the Sound volume detail from overlapping row
  option buttons and percentage labels, and size device lists and rows cleanly
  so standard output/input sets fit without clipping.
- Keep the bottom dock's default inter-icon spacing on both sides of an open
  window preview by scaling out the proximity wave as the preview expands and
  measuring neighbour displacement from the resting icon footprint.
- Preserve existing KDE Night Light schedules when toggling on, keep Night
  Light switch/status paused when an external resume is rejected, and group the
  Night Light intensity slider and settings action cleanly across On, Off,
  Paused, and Unavailable states.
- Hide vertical tick marks on settings sliders (`Size`, `Magnification`, and
  icon-size sliders) while preserving scale labels, replace **Edge distance**
  with a `0–48 px` slider that previews live on the dock like **Size** (and
  reverts on **Close**/**Escape**), and add **Off** to **Window previews**.
- Keep multi-monitor single-window dock previews working on secondary screens
  by preventing idle docks from releasing thumbnail tokens requested by another
  monitor's dock.
- Keep the sound-detail tabs and footer anchored when a device/application list
  is empty or unavailable, with a centered status that recovers with native data.
- Preserve visible control-centre keyboard focus during automatic Split-to-Compact
  transitions, let explicit `shown` and `showAll` overrides win over automatic
  panel omissions, and enforce automatic panel omissions in the live top-panel
  host.
- Restore the volume-indicator eye action from Remastered using Plasma's shared
  OSD preference, plus the native maximum-volume preference.
- Fix empty panel balloons by giving their clipping viewport the available width,
  avoid competing hover highlights and duplicate control-centre tile labels.
- Align the fullscreen menu's close control with one chrome gutter on the top
  and the side edge. The gutter is expressed in theme units and widens with the
  surface, so the control keeps the same distance from both edges instead of
  sitting at `largeSpacing` above and three units from the side.
- Stop the menu search field's clear control from painting its **Clear search**
  label into the search pill. The control is icon-only, so typing in the Normal or
  the Compact presentation no longer leaves a stray text fragment beside its
  glyph.
- Keep the dock's protocol-less edge fallback a thin edge target instead of a
  screen-wide input band. With a hidden left or right dock and no
  `kde-screen-edge-v1`, the mask covered the dock run across the whole screen,
  intercepted desktop input and revealed the dock from anywhere inside it.
- Refuse to remove a build tree this checkout did not write. `--remove-build`
  deleted any existing `PUNCHI_BUILD_DIR` without a cache or with a cache from
  another source; only this checkout's `build/` tree or a cache naming this
  checkout authorizes the removal now.
- Encode a container folder path through the native folder model instead of
  concatenating `"file://"`. A folder named with `#`, `?` or `%` kept the
  previous listing in the settings preview, so toggling a hidden entry could
  save names from the wrong folder.
- Keep a profile this build cannot apply instead of replacing it with defaults.
  A newer version and a version outside the supported range are logged, the
  session uses defaults and the store blocks its own writes, leaving the file
  untouched for the build that can read it.
- Keep the first character typed on the fullscreen menu grid in the search
  field, with the caret after it, instead of losing it while focus moved.
- Honor the KDE animation-speed preference in the fullscreen menu and in the
  top-bar quick-controls detail transition, matching every other surface.
- Open a focused dock tile's context menu with the Menu key or Shift+F10, and
  activate the current application in the menu-leader list with Return or Enter,
  including a visible current-row band.
- Reject an unknown **Minimise reaction** value in an imported profile and cap a
  container path at 4096 characters and its name and icon at 128 and 256
  characters without control characters; the add form enforces the same limits.
- Follow a live **Show menu button** change in an open settings draft instead of
  showing the previous switch state until the window is reopened.
- Pin an application from the dock's context menu in the same position the Add
  Item page uses: before a pinned Trash item, under one 32-item limit and one
  remove path shared by the dock, the item editor and the settings details pane.
- Run the 14 compositor-free Quickshell probes in the headless graph. They were
  labelled `session` and skipped by CI even though they load the shell offscreen;
  the `qml` label now covers them, while the four probes that pass
  `run-isolated.py --session` stay compositor-bound. The documented
  complete-graph command uses the configured `build/dev` tree instead of the
  empty `build/` path that reported zero tests.
- Hide the per-step tick marks on the top-panel brightness and volume sliders.
  The KDE style drew a short vertical mark for every input step, so the
  control-centre tracks looked striped; they now keep a single clean track
  without changing `stepSize`, snapping, keyboard control or the accessible
  value.
- Center the top-panel **Discover** update badge on the row's icon and label
  instead of the full `ItemDelegate`. The KDE style's asymmetric padding put the
  disc about 3 px above the content and highlight; the badge now follows the
  delegate's content geometry for **65**, **99+**, the hidden rest state and the
  applying glyph. Dock-icon badges keep their existing placement.
- Make the top panel's **Hide automatically** mode slide away and reveal from
  the top edge using the dock's auto-hide behavior.
- Restore focus to the trigger after a top-panel popup closes with Escape or an
  outside press. The restore now runs after the overlay finishes its own close
  focus handling and no longer rejects the enabled trigger just because its
  effective visibility is already false.
- Show **Do Not Disturb** as On or Off only after an asynchronous, typed and
  owner-checked read. A missing property, invalid type, lost owner or failed read
  now leaves the row unavailable instead of displaying the default Off.
- Keep **Safe to remove** unavailable when a removable drive still has a hidden
  or system volume mounted, and require a fresh UDisks2 snapshot before reporting
  the whole-drive removal as successful. Per-volume **Unmount** remains limited
  to the visible volume.
- Clear the style background on the top panel's popups so the shared
  balloon surface draws its rounded body and tail in the Punchi menu, the
  control centre and the calendar instead of a flat rectangle.
- Pin the top panel's quick-controls popup to the right edge of its
  screen. Its anchor binding did not follow the trigger's layout position, so it
  could open at the left edge instead of under the control-centre button.
- Stop a running installed copy before an install/update replaces it, then
  restart the updated copy automatically unless `--no-restart` is passed, so
  the new native plugin loads instead of the previous process keeping deleted
  libraries mapped.
- Reject a symlink, directory, FIFO, socket or device at the window-state
  registration path before opening it, so a foreign special file can no longer
  block `--register` or be removed. A non-Punchi regular file stays preserved.
- Discover Squash from KWin's `X-KWin-Exclusive-Category=minimize` metadata as
  well as the nested `exclusiveGroup=minimize` used by Magic Lamp, so both
  installed minimize effects appear in the selector and enter the recovery
  snapshot.
- Measure a settings save in UTF-8 bytes before replacing the profile, so a
  multibyte snapshot can no longer pass the 256 KiB guard and then fail to load
  on the next start. An over-limit save keeps the previous readable file.
- Run every isolated CTest probe against the build tree under test.
  `run-isolated.py` now receives `--build-dir`, exports it to child probes, and
  the setup-script and install mocks no longer inherit an external
  `PUNCHI_BUILD_DIR`; a focused regression uses two temporary trees to prove the
  selected QML artifacts.
- Install `scripts-user/lib/build-dir.sh` with the CMake layout, so the installed
  `start.sh` no longer stops with a missing-helper error. The install regression
  now invokes the installed `start.sh` and `restore-kde.sh` and verifies that
  startup resolves the installed QML plugin and backend.
- Persist the KWin minimize-effect recovery record before the first `kwinrc`
  write. A failed record save now leaves the shared configuration clean, and a
  failed `kwinrc` sync discards the unconfirmed writes while keeping the record
  for retry, so an effect selection cannot be applied without a recovery record.
- Search PunchiMenu by the desktop entry's generic name, keywords and desktop id,
  so `gimp` finds GNU Image Manipulation Program instead of only matching its
  long display name.
- Resolve the dock context menu's window actions by the application's desktop
  ID, so Close, Minimize and the other window commands appear for running apps.
- Offer only local KDE Places schemes (`file`, `trash`, `recentdocuments`,
  `activities`); a remote or custom KIO scheme is no longer passed to the
  launcher.
- Cap a folder listing at 5,000 entries, so a huge directory or an accidental
  mount point cannot fill the popup and its icon requests.
- Show application labels when the fullscreen menu opens before its surface is
  measured.
- Open the PunchiMenu dock balloon without the Qt SVG buffer warning: popup rows
  draw icons from a 64 px source and scale the scene transform instead of
  rasterising complex icons at 16 px.
- Quote the autostart icon path and escape control characters in its `Exec`
  value, so a checkout path with a newline cannot inject a desktop-entry key.
- Build the folder-container location with `QUrl::fromLocalFile`, so a configured
  path containing `#` or `?` opens instead of failing closed.
- Read the autostart entry through a 16 KiB bounded reader that rejects FIFOs,
  devices, oversized files and symbolic links before opening, so a foreign path
  cannot stall startup or be adopted.
- Remove a stale build tree only when its CMake cache names this checkout, so a
  `PUNCHI_BUILD_DIR` pointing at another project is never deleted.
- Treat an autostart entry as owned only when it carries the exact ownership
  marker and the exact launcher command, not when a foreign file merely contains
  the marker text.
- Check shell removal commands in the validation graph: a quoted variable followed
  by `/*` and a recursive removal without `--` fail the run.
- Install and check `procps` (`ps`), which the single-instance launcher and the
  setup progress report use, so a minimal container no longer starts a duplicate
  dock or hangs when it cannot inspect the lock holder. The headless adapter
  probe also tolerates the container-only KDE workspace session-backend setup
  message instead of failing on it.
- Flush the KWin `reconfigure` D-Bus call synchronously (with a 2-second bound)
  when restoring owned KWin minimize settings on shutdown or via
  `scripts-user/restore-kde.sh`, and avoid 32-bit integer overflow when scaling
  CUPS print-job sizes.

### Security

- Protect unreadable, corrupted, oversized, future-version, and empty
  settings profiles from being overwritten by defaults across edits and soft
  reloads (while allowing an empty file to migrate from a valid legacy
  `punchi-shell.json`), and preserve existing custom dock containers by
  normalizing only incompatible legacy icon paths to `"folder"` during restore.
- Require user ownership and non-symlink checks in `scripts-user/restore-kde.sh`
  and runtime lock cleanup before reading `instance.path` or executing a
  window-state backend, harden desktop-entry `Exec` quoting and temporary-file
  creation in setup scripts, validate distribution IDs used in build paths, and
  prevent symlink dereference when copying CI JUnit reports.
- Default balloon tooltips to plain text so untrusted window titles, Wi-Fi
  names, and tray tooltips cannot inject rich text.
- Restrict tray, DBusMenu, menu-button, and folder-container icon inputs to
  validated theme icon names (or bounded local image files for tray items),
  check declared PNG header dimensions before decoding untrusted tray and app
  icons, and reject cleartext `http:`, `qrc:`, control characters, and remote
  `file://` hosts in MPRIS artwork URLs.
- Write the live settings profile atomically with owner-only (`0600`)
  permissions, reject dangling symbolic links and disable direct-write fallback
  when writing profiles, and require absolute `XDG_CONFIG_HOME` paths.

## 0.2.0-beta.1 — 2026-11-11

### Added

- Add the fullscreen application menu: one overlay surface per screen, a dock row
  that opens it, search across name, title and description, and alphabetical,
  manual or category order.
- Add continuous scrolling to the fullscreen menu, with a wheel gesture that
  settles on the nearest row boundary, and keep the dock above the menu while it
  is open.
- Draw the menu close control with the user's window decoration and fall back to a
  theme icon when it is unavailable.
- Add per-screen and per-desktop placement: choose screens, virtual desktops and
  activities, keep the selection across hot-plug, and fall back to the primary
  screen while no selected screen is connected.
- Add a built-in Home folder container and a recent-applications container with
  Grid, List, Detail and Fan presentations.
- Add a Profile category that imports and exports a portable JSON profile.
- Resolve the first-run Browser item through KDE's preferred application instead
  of assuming Firefox is installed.
- Refuse to install or launch outside KDE Plasma on Wayland, and report an
  unsupported session at startup with a native system dialog.
- Add per-screen dock IPC commands alongside the existing primary-screen methods.

### Changed

- **Breaking:** Rename the public QML types to the `Punchi` prefix and empty the
  naming baseline. The native `Punchi.Kde` module keeps its own class names.
- Keep one emphasis band across the dock menu, container menu, folder arc and
  fullscreen menu, shared by pointer and keyboard.
- Persist every menu setting, including application order and the scroll bar, and
  move menu settings into their own category.
- Advance the profile schema to version 16. It adds per-screen, per-desktop and
  per-activity placement, the recent-applications container presentation, the
  application order and the menu scroll bar; version 15 profiles migrate
  `menuShowPageArrows` to `menuShowScrollBar`.
- Create one menu row delegate per section row instead of one per application, so
  the fullscreen menu stays responsive with 1000 applications
  ([#67](https://github.com/PunchiSoft/punchi-dock-quickshell/pull/67)).
- Keep the placement controls in the single-column settings card and scroll long
  pages inside the fixed window.
- Compress the dependency report, ask one decision at a time, and install the
  validation packages with the runtime and build groups.
- Treat Ctrl+C and a session logout as a stop without reporting an exit-status
  failure.
- Load the dock on the KDE stack Debian 13 ships, including Qt 6.8, KF6 6.13 and
  Plasma 6.3.

### Fixed

- Open the fullscreen menu at the top instead of at the last hovered cell.
- Keep full application and category rows visible across display sizes, and
  apply row snapping immediately when reduced motion is enabled.
- Paint the keyboard selection in the fullscreen menu and let a pointer that
  enters a cell continue keyboard navigation from there.
- Restore the container context menu, and stop the dock background menu from
  opening with a stray divider.
- Start the first-run Home container with Browse subfolders off.
- Correct the Debian runtime package mappings and offer the matching backports
  source with explicit confirmation.
- Name an invalid repository signature with the commands that correct the system
  clock, and name the next step when no package map exists.
- Load the settings user header with Kirigami Addons 1.16.
- Keep the dock visible when its edge borders another screen and inner-edge
  auto-hide leaves no strip to reveal from.
- Restart the assistant after updating the checkout so the post-pull action reads
  the new checkout.

## 0.1.47 — 2026-10-27

_Unpublished development baseline; this was not a released version._

- Add a **Made with love** section to the About page. It states that this is a
  native port of the Punchi Dock Remastered plasmoid, made for the community and
  built to go past what a plasmoid can do in KDE Plasma, links the original
  plasmoid, and closes with **Linux for everyone!**.
