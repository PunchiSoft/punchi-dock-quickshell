# Top panel

An optional bar at the top edge of the selected screens. It is off by default and
is enabled with **Settings → Panel → Show top panel**. Enabling, disabling,
saving and discarding follow the same draft, Apply, Accept and Close rules as the
rest of the settings window, without restarting Punchi.

<p align="center"><img src="../../assets/demo/top-panel-media.webp" width="760" alt="The top panel center pill and Clock Balloon Media tab showing live PipeWire audio spectrum bars, wavy playback progress and transport controls"></p>

<p align="center"><em>Top-panel center pill and Clock Balloon <strong>Media</strong>
tab with live PipeWire audio spectrum bars (2026-12-15 Fedora 45 / KDE Plasma 6.8.4
Wayland recording). See <a href="../../assets/screenshots/README.md">Screenshots</a>
for Dashboard, Performance, Desktops and Control Centre captures.</em></p>

```text
[Punchi]            [ 21:46 | Sat 5 Dec · CPU · EQ ]       [Search] [Quick controls]
    └─ About, System Settings, Discover,   │                    └─ Wi-Fi, Bluetooth, DND
       Recent, Monitor, Dock settings,     │                       brightness, volume,
       Suspend/Restart/Shutdown,           │                       media, storage, energy
       Lock/Log out                        └─ Clock Balloon (Dashboard, Performance,
                                              Media + PipeWire Spectrum, Desktops)
                                              or classic Calendar
```

The bar follows the active Plasma palette and icon theme. It is a separate
Quickshell layer surface, not a Plasma panel: Plasma keeps owning its panels,
`org.kde.StatusNotifierWatcher` system tray host, notifications and polkit, and
Punchi never claims watcher ownership or registers a second session service. A
passive top-bar tray strip (`topBarThirdPartyTrayEnabled`, on by default and
configurable in Settings) connects strictly as a `StatusNotifierHost` client
for third-party desktop apps without replacing Plasma's tray.

## Placement and lifecycle

- One bar exists per screen allowed by the panel's placement settings. Its
  visibility mode operates independently of the dock's automatic hiding.
- The bar is anchored to the top edge. **Always visible** reserves its logical
  height so maximized windows start below it.
- **Hide automatically** leaves the desktop's full height available. Move the
  pointer to the top edge to reveal the bar. It stays open while the pointer is
  on it, a popup is open, Punchi's settings are open, or a verified critical
  control is active (such as an active Spectacle screen recording, a KDE Portal
  screen-cast/remote-desktop session, an in-use PipeWire camera, or a CUPS
  printer fault). It slides away after a short delay once the last active
  condition clears and respects reduced motion. The shared-edge preference also
  applies when another screen borders the top edge.
- **Accordion mode** (**Settings → Panel → System tray → Tray behavior**, `topBarTrayAutoHideEnabled`, off by default) groups
  automatic non-pinned panel indicators and third-party tray items behind an
  independent horizontal chevron to the left of the permanent area. Mouse
  interaction on the chevron is hover-only (120 ms open delay, 450 ms close
  delay, with no click-to-pin latch); keyboard (`Space`/`Return`, `Escape`)
  and direct touch reveal and dismiss the group independently per screen. Five
  opening animation styles are available (`topBarTrayRevealAnimation`):
  **Elastic** (default, with the compact menu search rebound and icons
  unfolding in sequence from the arrow),
  **Slide**, **Fade**, **Slide and fade**, and **None**, all respecting reduced
  motion. Verified critical items (Spectacle recording, KDE Portal screen-cast,
  active camera, printer error) stay fixed and operable outside the collapsible
  group and are removed from overflow even when configured as **Always hidden**,
  without force-enabling third-party tray tracking when disabled. Unverified
  third-party recorders (such as OBS Studio) keep their native tray actions
  without automatic critical hold. The static preview compares the tray at
  rest and on hover even when the mode is off. Only the opening animation
  selector is disabled in that case. When there is too little space to reveal
  the whole group, the panel falls back to its normal icon layout.
- **Fullscreen takes priority on the covered screen**, including while
  recording. The panel stays hidden and its top edge is inactive. Use the
  recorder's global shortcut or leave fullscreen to reach its tray control.
  The panel rechecks active conditions on return. Other screens keep their
  own visibility policy.
- The surface stays transparent and input-transparent outside the bar and the open
  popup. Popups are clamped inside their screen.
- When **Floating** is set to **Panel** and **Always visible** is active,
  **Attach on window contact** (`topBarFloatingAttachOnContact`, enabled by
  default in **Settings → Panel → Top panel**) smoothly docks the floating pill
  into a full-width edge ribbon without corner gaps whenever a window touches
  the bar's reserved edge.
- Turning **Show top panel** off unloads its windows, placement policies and
  providers. Punchi Menu remains available. After the panel is turned off or a
  popup releases its contents, allocator cleanup waits until Punchi Menu and
  the top-panel popups on every screen have finished closing. On glibc, this
  returns already free heap pages when possible. Qt manages its own QML objects
  and image caches.
- **Screens and desktops** in Settings → Panel can follow the dock's screen
  set (the default for new and old profiles), show on all screens, or use a
  panel-only selected list. Virtual desktops and KDE activities default to all;
  selected sets are intersected with the screen filter. A saved connector that
  is temporarily disconnected keeps its id. Settings marks the disconnected
  connector and identifies which screen is providing the temporary fallback.
- **Top bar over Punchi Menu** is independent from the bottom dock's
  **Dock over the menu** option. It is off by default, including for old profiles
  that predate the key. When off, the bar hides its visual and interactive
  surface while Punchi Menu is mapped, including the closing fade, but keeps any
  exclusive space it owns so maximized windows do not resize. When on, the bar
  uses the Overlay layer and the menu reserves the effective bar height inside
  its own layout. The bar returns after the menu has fully left the screen.

## Contents

| Control | Behavior |
| --- | --- |
| **Punchi** | Compact menu with **About This Computer…**, **System Settings…**, **Discover**, **Recent Files**, **System Monitor…**, **Dock Settings…**, and the session actions **Suspend**, **Restart…**, **Shut Down…**, **Lock Screen** and **Log Out &lt;user&gt;…** (with elided display name and passive right-aligned KDE global shortcut keycap pills joined by `+` read from `KGlobalAccel` when assigned) |
| **Search** | Opens KRunner once per gesture through its `org.kde.krunner` D-Bus interface, falling back to the fixed `krunner` executable when no instance owns the name |
| **Quick controls** | A compact card with Wi-Fi and Bluetooth, paginated shortcuts including Do Not Disturb, **Storage** with device count, **Block sleep and screen locking**, **Display Configuration** (KScreen OSD selector), optional Spectacle capture and recording, **Peek at Desktop**, **Airplane Mode**, **Wi-Fi Hotspot** (when supported by the wireless device), and up to 10 user-pinned quick-launch apps, plus brightness, volume, and contextual MPRIS playback |
| **Clock** | Time and date from the system locale and time zone, configurable in position (**Center** Clock Well or **Right**) and popup mode (segmented 4-tab **Balloon** by default or classic **Calendar**), with optional CPU `%` and active MPRIS equalizer standby pills inside the Clock Well |

The quick-controls card is pinned to the right margin of its screen and groups
connectivity, state, level bands and conditional context into quiet sections. Any open
popup closes with Escape or an outside click and returns focus to its trigger. Only one popup is open at a time. Icon-only triggers keep their
accessible names, the clock always exposes its full date and time to assistive
technology, and the bar keeps every action when it is too narrow to show labels.
The shortcut row sits below connectivity and fits up to four icon-only tiles
per page, centering enlarged theme-colored icons from the user's KDE icon theme
without inline labels (top-bar indicators remain symbolic) and surfacing each
tile's label in a hover tooltip and accessible name. Additional pages appear when
the available width or the number of visible shortcuts requires them, and
remaining unoccupied slots on the last page display centered **+** placeholder
tiles (`Add` tooltip/accessible name) while fewer than 10 quick apps are pinned.
Clicking **+** opens an inline searchable application picker to pin installed
applications into Control Centre (resolving each pinned desktop entry's full-color
icon and display name by exact `desktopId` via `DockItemCatalog::applicationByDesktopId`);
left-clicking a pinned app launches it, and
right-clicking (or pressing Menu / Shift+F10) opens its native context menu (including pin removal, also manageable from
**Settings → Panel → Control centre**). Users can switch pages with mouse-wheel
or touchpad scrolling using the shared elastic transition (reduced motion settles
immediately), clicking the page dots, or moving focused tiles with the arrow,
Home and End keys. **Storage** shows the connected device count. **Display
Configuration** appears between **Block sleep and screen locking** and
**Screenshot** when `org.kde.kscreen.osdService` is available (auto-shown with
multiple displays), opening KDE's native display mode selector on click and
`kcm_kscreen` on right-click. When Spectacle is installed, **Screenshot** and
**Record Screen** close the centre and open KDE's native region selector.
**Airplane Mode** toggles Wi-Fi, Bluetooth, and optional NetworkManager WWAN
radios together (stopping any active hotspot when enabled) and restores
previously active radios when disabled without overriding hardware switches.
The previous radio state survives turning the panel off and on during the same
Punchi session. If a restore request is rejected, the next click retries the
remaining radios. When NetworkManager reports AP capability
(`NM_WIFI_DEVICE_CAP_AP`), **Hotspot**
starts or stops the saved Access Point connection on left-click or opens the
inline Wi-Fi Hotspot configurator on right-click (`Menu` / `Shift+F10`).

The bar uses a short hover fade. The quick-controls card scales from the
gear button with a short rise and fade and the same elastic easing as the
compact Punchi Menu search. Press the gear during the close to reverse the
transition. Reduced motion skips the reveal and close animations. The Punchi
menu and calendar appear without animation.

### Brightness and Color & Control Centre Dark Mode

The **Brightness and Color** panel detail (`PunchiTopBarBrightnessDetail`)
groups per-display brightness sliders from PowerDevil (with a **Sync** toggle
when multiple controllable displays exist), a **Keyboard Backlight** card
(`org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl`) when
hardware support is reported, a header **Display configuration** action
(`kcm_kscreen`), and a **Night Light** card with semantic warm status
emphasis, enable/disable toggle, collapsible thermal intensity slider
(`0–100%` mapped to `6500 K–1000 K` with live KWin preview), **Schedule** /
**Always On** / **Pause** mode controls (`kwinrc [NightColor] Mode`), and
footer **Night Light** settings (`kcm_nightlight`) via `org.kde.KWin.NightLight`
and `kwinrc` (`[NightColor]`). The Night Light controls expand while Night Light
is enabled (disabling the thermal slider while paused), and closing the view
stops any active preview. When Night Light is actively running, the panel
indicator switches to `redshift-status-on-symbolic`.

The Control Centre includes an extra **Dark mode** toggle (`PunchiTopBarThemeControl`)
backed by `kdeglobals` (`DefaultLightLookAndFeel` / `DefaultDarkLookAndFeel`),
`plasma-apply-lookandfeel`, and **Theme settings** (`kcm_lookandfeel`).

### Power and battery

The **Power and battery** indicator uses KDE PowerDevil and UPower via
`PunchiEnergyService` and `PunchiEnergyAdapter`. It stays in the panel while
the system reports supported power controls or batteries, including at full
charge and in the default profile. Battery-free systems show **Power
Management** and the available power controls. Clicking the icon opens the
power detail balloon. Battery and lid information
uses the hardware reported by the system. The hover balloon shows battery
status, estimated time when available, and the current power profile.
Middle-clicking the indicator toggles the manual sleep and
screen-locking inhibition lease. Scrolling steps through the available power
profiles. Right-click opens an anchored balloon with **Show Energy Information**,
the optional battery percentage chip, and **Configure Power Management**.
The chip appears next to the battery icon until UPower reports a full charge.
The detail view exposes the advertised power
profile selector, per-battery charge, health and charge-threshold rows, manual
inhibition switch with consumption warning, external-monitor lid note, active
external inhibitions, and a link to **Power Management** (`kcm_powerdevilprofilesconfig`).

### Clock formats

**Settings → Panel → Clock & Dashboard** chooses the time and date independently. The system
format is the default, so a profile that predates these selectors keeps the
regional formats it used before. The preview uses 3 December 2026 at 09:08:07 in
the current desktop locale.

| Time | Example |
| --- | --- |
| System format | The regional short time, such as `9:08 a. m.` |
| 24-hour | `09:08` |
| 24-hour with seconds | `09:08:07` |

| Date | Example (Spanish) |
| --- | --- |
| System short format | `03-12-26`, according to the locale |
| Numeric, two-digit year | `03/12/26` |
| Numeric, four-digit year | `03/12/2026` |
| Abbreviated day and month | `jue 3 dic` |
| Day and month names, two-digit year | `jueves 03 de diciembre 26` |
| Day and month names, four-digit year | `jueves 03 de diciembre de 2026` |
| Hidden | Only the time is shown |

The named forms use the locale's names and order; the Spanish variants use the
examples above. The separator appears only when the clock shows both parts. The
clock uses the shared `SystemClock` and switches to second precision only while
the seconds format is selected. When the full date does not fit after the
permanent bar actions, the clock uses the brief form (named long to named short,
named short to abbreviated day and month, abbreviated day and month to numeric
short, numeric long to numeric short) and then time only;
the stored preference does not change. Existing regional defaults keep time only
on narrow bars. The tooltip keeps the full selected timestamp when a date is
selected; a hidden date keeps the full regional timestamp available in the tooltip.
The accessible name always carries the full regional date and time. The clock still opens its configured popup by pointer or keyboard,
and the other bar actions keep their positions while the seconds change.

### Clock Well & Telemetry Balloon

By default the bar places a recessed **Clock Well** in the center (`center`
alignment) opening the segmented **Clock Balloon** (`balloon` popup mode).
Its padding and pill heights adapt to the bar's interactive interior height so
top and bottom clearance stay proportional across manual bar sizes.
Users who prefer the classic layout can switch **Clock position** to **Right**
or **Clock popup** to **Calendar** in **Settings → Panel → Clock & Dashboard**; saved
profiles that explicitly configured an older layout keep their choice and
changes apply live without a restart.

In recessed mode, lightweight standby indicators sit alongside the time
when enabled in **Settings → Panel → Clock & Dashboard**:

- **CPU pill**: displays the live CPU percentage sampled only while the bar is
  mapped and the pill is enabled.
- **Weather pill** *(optional)*: displays the configured city's current
  condition icon and temperature when forecast data is available.
- **Media equalizer pill**: three theme-colored animated bars shown while an
  MPRIS player is actively playing (static under reduced motion).

The **Clock Balloon** uses the Dashboard height for all four tabs.
The history chart and equalizer sliders expand to use spare space. Taller
content scrolls within its tab. The balloon organizes four tabs using KDE theme surfaces, paired with
a separate framed **Dashboard settings** gear button (`settings-configure`) to
the right of the tab bar capsule. From any tab it closes the popup normally and
opens **Settings → Panel → Clock & Dashboard** at the start of the **Dashboard &
Media** card (**Weather temperature unit**), preserving any unapplied draft
edits:

1. **Dashboard**: full-width system summary card at the top (distribution logo,
   universal OS name, KDE Plasma and Wayland/session summary sampled via
   `DistributionInfo`, live `up <time>` shortcut to System Monitor, and a
   4-column host row for Kernel, Host, Compositor/Qt version, and Shell),
   paired below with an interactive compact calendar with ISO-8601 week
   numbers (`PunchiTopBarCalendar`, also shown in classic Calendar popup mode)
   on the left and the **Telemetry** (CPU/RAM/Disk plus optional vendor-colored
   GPU and CPU/GPU temperatures), **Power profile**, and **Weather** cards on
   the right. **Power profile** (`PunchiTopBarPowerProfileCard`) provides a
   3-mode switcher backed by PowerDevil with live `KGlobalAccel` shortcut keycaps (such as `Meta + B`),
   configurable active mode tinting across the full Dashboard card and its
   selected segment, with custom colors also used by the panel indicator
   (`red` Performance, `normal` Balanced, `blue` Power Save by default in
   **Settings → Panel → Clock & Dashboard**), and KDE Power
   Management link (`kcm_powerdevilprofilesconfig`), plus the **Weather** card
   (`PunchiTopBarWeatherCard`) with a subtle condition-aware sky backdrop and
   watermark, an explicit unconfigured prompt, a centered shared busy indicator
   (`PunchiBusyIndicator`) during initial forecast loads and city/unit changes
   (pausing when hidden or under reduced motion), an on-demand centered
   city/commune search dialog (`PunchiTopBarWeatherPicker`) hosted over a
   theme-aware flat translucent scrim inside the non-sizing balloon overlay
   (showing wrapped city names with distinct `admin1 · country` context, an
   explicit close button, pinned header/search/footer with results-only
   scrolling, stable Dashboard geometry, two-step Escape dismissal, and
   unloading when closed), 3-day forecast, and
   direct buttons for KDE's native Weather widget
   (`plasmawindowed org.kde.plasma.weather`) and Regional Settings
   (`kcm_regionandlang`).
2. **Performance**: native CPU, Memory, optional vendor-colored GPU (AMD red,
   Intel blue, NVIDIA green), and Root Disk `/` ring gauges (four rings when a
   GPU sensor is present, keeping Disk `/` visible). **Recent activity** shows
   up to 60 seconds of CPU, memory and available GPU usage. Hover to inspect a
   reading. The tooltip follows the sample and identifies gaps in the history.
   Hover over a selectable gauge for help. Select it to isolate its line and
   select it again to show all curves.
   The chart reuses existing samples in memory and leaves gaps when readings
   are missing. Smooth curves pass through actual readings without adding peaks.
   Disk capacity stays separate. An alert tints the affected gauge and the
   details card names the most severe condition. Hover over a highlighted
   gauge to see its severity, reading and configured threshold. The root
   disk also shows available space when known. Thermal alerts use sensor
   temperatures, independently of processor load. The details card pulses
   three times on entering a critical state and stays tinted until recovery.
   Reduced motion suppresses the pulse. Below the graph is the same
   Power profile selector used in Dashboard and a details card with CPU/GPU
   temperatures and load averages (`1m · 5m · 15m`). Telemetry is powered by
   `SystemTelemetryControl`
   reading `/proc/stat`, `/proc/meminfo`, `/sys/class/hwmon` (`amdgpu`,
   `radeon`, `nouveau`, `i915`, `xe`), `QStorageInfo`, Linux DRM sysfs, and
   lazy `libnvidia-ml.so.1` NVML telemetry (skipping suspended `D3cold`
   dGPUs) strictly while an active visible consumer requests it.
3. **Media**: active player chip with quick multi-player switching,
   capability-gated **Focus** button (`canRaise` with desktop-entry Wayland
   activation fallback to bring the playing application's window to the front,
   tooltip `Bring <player> to front`), selectable player layout in **Settings →
   Panel → Clock & Dashboard → Media** (`topBarClockMediaLayout`: **Classic**
   stacked default or **Side artwork** placing the scaled artwork on the left
   with metadata, spectrum aligned to the progress bar, wavy progress track and
   transport controls stacked on the right, automatically falling back to
   stacked on narrow balloons below `420 px`, accompanied by a static schematic
   preview of the selected artwork, spectrum and controls), selectable artwork frame in **Settings → Panel →
   Clock & Dashboard** (**Default (rounded)**, **90s Cassette** with tape reels, or
   **2000s CD** spinning inside an un-rotated circular rim when playing, all
   clipped in a single analytic SDF pass via `Kirigami.ShadowedTexture` and
   `Kirigami.ShadowedRectangle` and paused when hidden, paused, or under
   reduced motion), track/artist/album/player metadata, guarded seeking on `PunchiTopBarMediaProgressTrack` (with a `4×15 px`
   handle and `6 px` wave clearance), capability-gated **Shuffle** and 3-state
   **Repeat** (**None** / **Track** / **Playlist**) controls, and an optional
   real-time 24-band PipeWire audio monitor spectrum (`PW_KEY_STREAM_MONITOR`,
   labeled `"Punchi Dock Audio Visualizer"` in `AudioSpectrumControl`) that
   attaches passively to the default output monitor and runs **only** while the
   **Media** tab is open, playing, and **Audio spectrum in Media tab** is
   enabled, using a multicolor Plasma-theme frequency gradient by default (or
   monochrome accent in **Settings → Panel → Clock & Dashboard**). **Settings → Panel →
   Clock & Dashboard** notes alongside the spectrum toggles that the PipeWire monitor is
   read-only and does not activate any physical microphone. Below the player sits
   **PunchiSound** (`topBarClockMediaEqualizerEnabled`, shown by default in
   **Settings → Panel → Clock & Dashboard → Media**, with audio processing off
   until switched on in one click) alongside the **Audio output** selector
   anchored on the right of its header (or below the player when PunchiSound is
   hidden). The selector lists physical PipeWire outputs filtered by the active
   device profile, distinguishes active Bluetooth Hands-Free (`HFP/HSP`) routes
   from A2DP playback, scrolls long names smoothly on hover or keyboard focus
   (respecting reduced motion), and shows the system device description on hover.
   With PunchiSound off, the saved preset
   and curve stay visible in muted colors. Use the main switch to enable
   editing and processing. Output volume and mute remain independent.
   PunchiSound pairs two independent selectors —
   **Equalizer** and **Sound mode**. Choose **Flat**, **Powerful**, **Bass Boost**,
   **Vocal**, **Rock**, **Soft**, **Pop**, **Electronic**, **Hip-hop**, **Jazz**,
   **Classical**, **Acoustic**, **Less bass** or **Less treble**. The native preset dropdown
   shows up to five rows and leaves the EQ plot in place. Scroll or use the arrow
   keys to browse, press Enter to select or Escape to cancel. For a **Custom**
   curve, adjust any of the six bands (`60 Hz`, `170 Hz`, `400 Hz`, `1 kHz`,
   `3.5 kHz`, `10 kHz`) from `-12.0` to `+12.0 dB` in `0.5 dB` steps.
   Focus a band before using the mouse wheel or use the arrow keys.
   Middle-click or double-tap a band to return it to 0 dB.
   **Reset** restores the flat curve and keeps your sound mode and intensity.
   Use the **Sound mode** switch to enable **Auto**, **Music**, **Cinema**,
   **Games**, **Voice** or **Night**. The first activation selects **Auto**.
   Switching it off leaves EQ active and remembers the last mode for that
   output. The vertical **Effect** slider (`0–100%`, accessible as **Intensity**)
   stays to the left of system **Volume** and displays `—` when disabled. While EQ is enabled,
   a virtual stereo sink and passive playback stream stay linked through
   WirePlumber. Switching modes or turning **Sound mode** on or off blends
   the two signals over 40 ms without reconnecting the player. EQ alone
   retains the six bands and automatic preamp attenuation. Its 64-sample
   delay matches the active limiter so both signals stay aligned during
   the blend. Turning off the main EQ or changing output rebuilds the route. Capture retains each buffer
   until playback processes it (PipeWire asynchronous capture, available in
   headers since 0.3.73). Older builds fall back to the PipeWire EQ-only filter chain. Punchi processes both
   channels in memory at 48 kHz. PipeWire converts other device rates.
   The limiter uses 4× interpolation and a 64-sample lookahead (1.33 ms at
   48 kHz). This is the lookahead alone, excluding graph and device latency.
   The internal design targets are −1 dBTP for wired and HDMI PCM and −2 dBTP
   for Bluetooth and internal speakers. An additional 1 dB reserve reduces
   interpolation error. The budget includes positive gain estimated from the
   reported cubic volume scale. With a sound mode enabled, half the gain
   above 100% (in dB) is reserved in the preamp. Quiet passages can use the
   remaining gain. A stereo-linked soft knee progressively reduces louder
   peaks, accounting for the full output boost. **Anti-clipping** displays a negative dB value for
   the largest limiter reduction in the most recently sampled audio block,
   refreshed every 100 ms. It excludes static EQ attenuation and mode
   compression. **Smart anti-clipping** indicates that the
   limiter is processing audio buffers for the selected mode. While adjusting
   the same mode, the header shows the last confirmed preamp in dB. It cannot certify the
   acoustic level, receiver gain or signal after Bluetooth encoding.
   Until playback starts the indicator stays hidden. On a stream error Punchi
   attempts to return to EQ-only processing. Settings exposes 4 slider color styles
   (`topBarMediaEqColorMode`), per-output saved profiles (`topBarMediaEqProfiles`,
   bounded to 32 entries keyed by PipeWire `node.name` with optional additive
   `soundMode`, `lastSoundMode` and `intensity` fields, switching the mode off on detected shared-node port changes), a collapsible **Advanced audio**
   section (listening precautions, methodology, limits, and credits), and
   **Settings → General → Notices and warnings → Show audio popup warnings**
   (`audioWarningsEnabled`, on by default), which shows non-focus-stealing 5-second
   native Punchi overlays at the bottom right, independently of notification
   ownership and only while the screen is confirmed unlocked, on first explicit
   PunchiSound mode activation per saved
   profile and when
   system volume crosses above `100%` (with hysteresis re-arming at `<= 100%`,
   leaving visual boost indicators intact when disabled and never modifying
   system volume). Research and engineering by PunchiSoft / Cristian Munoz with
   technical assistance from OpenAI Codex; no proprietary OEM coefficients or
   persistent `~/.config/pipewire/` files are distributed or written.
   At 32 saved outputs, new devices cannot enable the EQ. Existing profiles
   remain editable. Switching outputs stops the old filter before loading the
   next profile. In the fallback filter chain, boosts require matching volume feedback on both channels.
   Removing the last conflicting EQ node restores the selected profile.
4. **Desktops**: interactive horizontal workspace strip backed by KWin's
   `org.kde.KWin.VirtualDesktopManager` D-Bus interface (`VirtualDesktopControl`)
   to switch, create and remove Plasma virtual desktops using proportional
   screen-aspect cards (`16:9` default or active screen aspect ratio), hover
   window tooltips, KWin **Overview** and **Cube** effect triggers
   (`org.kde.kglobalaccel` `/component/kwin`), a direct Virtual Desktops KCM
   settings button (`kcm_kwin_virtualdesktops`), and a per-desktop interactive
   window list with direct window activation. The list uses the remaining
   height for complete rows. The active window appears in bold when reported
   by KDE. Hover or focus a truncated title to read the available name.

### Control centre size

**Settings → Panel → Control centre** offers five profiles and a Custom switch.
The profile applies live, without restarting Punchi:

| Profile | Width | Content height | Connectivity |
| --- | --- | --- | --- |
| **Auto** | The largest profile that fits | The largest profile that fits | Chosen profile |
| **Small** | 17 grid units | Up to 16 grid units | Wi-Fi and Bluetooth in one column |
| **Medium** | 21 grid units | Up to 24 grid units | Two columns when the inner width fits |
| **Large** | 26 grid units | Up to 32 grid units | Two columns when the inner width fits |
| **Full height** | 21 grid units | Fills the space below the bar | Two columns when the inner width fits |
| **Custom** | 21 grid units × 75–150 % | Content and available space | Two columns when the inner width fits |

**Auto** calculates the profile per monitor. It chooses the largest of Large,
Medium and Small whose width fits one third of the available width and whose
whole card, with its tail and insets, fits two thirds of the height under the
bar. If none fits, Small is used with its width and height clamped to the real
space. **Full height** keeps the 21-unit width and fills the usable area below
the bar even when the card has little content; overflow keeps scrolling inside
the card. The popup is limited to the monitor's usable rectangle, counting the
bar anchor once and the Punchi dock's reserved edge once; margins are applied
once. A reserve owned by another Plasma panel is outside what the Wayland
client surface exposes and remains a manual compatibility check.

Enabling **Custom** disables the profile selector and shows a slider from 75 to
150 %. The current percentage is visible and the slider, selector and switch are
keyboard operable with accessible names; focus stays on a valid control when the
selector is disabled or the slider is hidden. Turning Custom off hides the slider
and reapplies the last selected profile; the percentage is retained for the next
time Custom is enabled. A profile that predates the modes and stored only the
numeric percentage opens as Custom with that same percentage, including 100 %;
an explicit mode in a newer profile is respected. The profile keeps the last
selected mode, the Custom state and the percentage. The Quick controls card keeps
the same clamping and focus policy as the calendar and the Punchi menu.

### Menu button

Settings → Panel → Top panel → **Menu button** customizes the left trigger:

- **Icon** shows a live preview and **Choose…** opens the reused
  `PunchiIconChooser`, with the active Plasma theme's categories and search.
  OK applies the highlighted icon; Cancel keeps the icon that was stored before
  the dialog opened. **Default** restores `start-here-kde`. If the stored name
  no longer exists in the active theme, the panel and the preview draw
  `start-here-kde` while the saved name is kept, so a theme change does not
  erase the preference.
- **Show text** is on by default. Turning it off leaves the icon only and keeps
  the accessible name `Punchi menu` and the action that opens the menu. The
  custom text stays stored and is still in the field when the switch returns.
- **Text** is a one-line custom label, visible while Show text is on. Empty or
  whitespace-only text displays `Punchi`; any other text is the label. The label
  is plain text in the theme font, capped at 12 grid units and elided with an
  ellipsis. If the panel is too narrow for labels, the icon and the open action
  remain.

The changes apply live without restarting the panel and are saved in the profile,
including export and import. A profile that predates the fields keeps
`start-here-kde`, shows the text and uses `Punchi`. The selector and the dialog
are keyboard operable; closing the chooser returns focus to the Choose button.

## Punchi menu

The left button opens a compact menu whose destinations stay in KDE:

- **About This Computer…** opens `kcm_about-distro` through the KDE settings
  launcher, with KInfoCenter as the executable fallback.
- **System Settings…** opens System Settings without a module argument;
  **Discover** opens the installed Discover application.
- **Applications** keeps the existing fullscreen PunchiMenu, and
  **Dock Settings…** keeps the project settings window.
- **Recent Files** shows a side submenu with recent local files from the current
  KDE activity. It shows up to eight files at once, with scrolling for more.
  On narrow screens it uses the main menu space with a Back action. Selecting
  a file opens it in KDE's preferred application for its type. The dock keeps
  its own recent-application list.
- **System Monitor…** opens the Applications page of KDE System Monitor with
  fixed arguments. **Force Quit…** is not offered: no cancellable, verified
  Wayland selection flow was found in the installed KWin; the label is not used
  as a substitute.
- **Suspend**, **Restart…**, **Shut Down…**, **Lock Screen** and **Log Out…**
  use KDE's public `org.kde.kworkspace.SessionManagement` contract. The adapter
  revalidates readiness and capability at every activation, uses `ForcePrompt`
  for restart, shutdown and logout, and never runs a terminal power command.
  A capability reported as unavailable leaves its row disabled.

No session action was executed during automated validation; the confirmation
dialog and physical suspend are manual checks. In the tested Plasma session the
adapter reported `canSuspend=false` and the other four capabilities available.

## Quick controls

Each control reads a public provider and reports only what that provider
confirms. A requested change stays pending until the provider reports the new
state; a provider that fails or never answers keeps its previous state and shows
an explicit short result instead of claiming success.

| Control | Provider | Behavior |
| --- | --- | --- |
| **Brightness** | PowerDevil `org.kde.ScreenBrightness` | Shows the internal display first, otherwise the first display with a real range; the slider is clamped to the provider range, the value is read back after the write, and a missing provider or display leaves the row disabled |
| **Volume and mute** | Quickshell's PipeWire service (`Pipewire.defaultAudioSink`) | Acts on the ready default sink, reflects external volume and mute changes, keeps mute independent from volume, mirrors an amplification the provider already reports, and refuses a late slider value when the sink identity changed during the gesture |
| **Now playing** | Quickshell's public MPRIS service | Picks a playing player first, otherwise the first controllable one; shows its announced title/artist and only the transport actions it reports; the section disappears when no player exists |
| **Do Not Disturb** | Plasma's `org.freedesktop.Notifications` `Inhibited` property + `plasmanotifyrc` (`[DoNotDisturb] Until`) | Shows On or Off only after an asynchronous read returns a boolean for the current service owner, and toggles persistent manual Do Not Disturb via `plasmanotifyrc` without modifying external app/fullscreen inhibitors. Keeps Plasma's notification server ownership and opens `kcm_notifications` for rules and exceptions |
| **Wi-Fi & Hotspot** | Quickshell's NetworkManager provider (`Quickshell.Networking`) + `WifiConnector` and `NetworkRadioControl` (`org.freedesktop.NetworkManager` D-Bus) | Reflects the confirmed radio state, hardware block, connection, active **Disconnect** action, and network name. While its detail is open it enables NetworkManager scanning and lists visible networks with signal, security and saved/connected state; **Scan for networks** restarts the scan. Saved/open networks connect directly, unsaved WPA/PSK/SAE networks expand an integrated passphrase card (show/hide toggle, length hint, **Auto-connect** checkbox, **Authenticating…** state, and preserved input on rejection), and EAP/unsupported networks open KDE Network Settings. On AP-capable adapters (`0x40`), an inline **Wi-Fi Hotspot** section activates/deactivates saved AP connections or creates a WPA2 shared hotspot directly via NetworkManager D-Bus without storing passphrases locally |
| **Airplane Mode** | `PunchiAirplaneModeService` coordinating Wi-Fi, Bluetooth, and `NetworkRadioControl` (`WwanEnabled`) | Disables active Wi-Fi, Bluetooth, WWAN, and any running Hotspot together while snapshotting previously enabled radios so turning Airplane Mode off restores them without overriding hardware RFKILL blocks |
| **Bluetooth** | Quickshell's BlueZ provider (`Quickshell.Bluetooth`) | Reflects adapter presence, power (`Switch` in both card and detail), discovery status (`discovering` toggle in detail header), and Blocked state, handles several adapters through the provider default or first adapter; lists devices sorted Connected → Paired → Available with device icons, reported battery percentage, inline **Disconnect**, expandable **Connect**/**Forget**/**Pair & Connect** drawers, and header **Pair new device…** opening KDE's pairing wizard so BlueZ agent PIN prompts stay in KDE |
| **Removable storage** | UDisks2 D-Bus + `QStorageInfo` + KIO (`OpenUrlJob`) | Lists removable and USB-attached (`ConnectionBus: usb`) drives with non-system filesystem volumes and mounted capacity bars; unmounted volumes offer **Mount and open** and **Mount**, mounted volumes offer **Open** and **Unmount**, and **Safe to remove** unmounts every visible mounted filesystem of a drive. In Control Centre, clicking the monochrome Storage tile (`device-notifier-symbolic` + count badge) toggles an inline scrollable drawer without changing Control Centre height, while hotplugging a new drive auto-opens the top-bar balloon when the panel is idle |

The brightness and volume sliders keep one clean track: the per-step tick
marks the KDE style would draw are hidden, while the input step, snapping,
keyboard operation and accessible value stay unchanged.

**Safe to remove** never forces an unmount, ejects media or powers a drive off.
Hidden and system volumes are not rows, but their mounts still block whole-drive
removal; a per-volume action remains limited to its visible volume. Success is
reported only after a fresh UDisks2 snapshot confirms that no relevant filesystem
of the drive remains mounted. Busy, protected, rejected, timed-out and disconnected
results are reported separately and the device stays listed for another attempt.

The KDE settings links open the network, Bluetooth, sound, notification and
removable-device modules with fixed identifiers. They sit in the section they
configure. The Wi-Fi and Bluetooth tiles open details within the centre. The
Wi-Fi list comes from the live NetworkManager scan: the provider scanner starts
when the detail opens, stops when it closes, and **Scan for networks** restarts
it. Each network shows its signal, whether it is secured and whether it is
connected, saved or still connecting. If the provider exposes no scanner
support, the known networks stay listed and the scan action is absent. The
Wi-Fi and Bluetooth tiles open their detail from the title or padding.
If the network provider is unavailable, either part of the Wi-Fi tile opens
KDE's network settings. The whole tile shows one hover or keyboard focus band,
and the radio switch and gear keep their own actions. The Bluetooth list
reflects the devices reported by the current
provider. The detail opens from its tile, respects reduced motion, and returns
focus to its tile when closed with Back or Escape.
The gear opens the corresponding KDE settings and Bluetooth pairing still opens
the KDE pairing wizard.

## Limits

- **Force Quit…** is not offered until KWin exposes a verified, cancellable
  Wayland selection flow; **System Monitor…** is the honest fallback. Session
  action confirmation, physical suspend, real About/Discover/System Monitor
  launches and recent-application activation are manual checks.
- Plasma owns notification history and popups. Punchi can open the native
  history when the Notifications widget has an activation shortcut.
- The panel does not read or change plasma-pa's amplification preference: it
  mirrors a boost the provider already reports and never introduces a higher
  maximum by itself.
- Do Not Disturb keeps Plasma in ownership of `org.freedesktop.Notifications`
  by default. `NotificationStateControl` observes owner changes passively via
  `QDBusServiceWatcher`, resolves the unique owner asynchronously with
  `GetNameOwner` (`setAutoStartService(false)`), reads `Inhibited` from that
  confirmed unique owner without auto-starting an activatable service, and
  distinguishes a confirmed settled absence from a pending read, a bus error, or
  an owner lacking `Inhibited` (using a single cancellable settling timer per
  continuous absence episode). The Control Centre tile keeps manual preference
  (`Accessible.checked` and click target) separate from confirmed effective
  inhibition, highlights only when both agree as active, shows a single static
  symbolic status mark for external inhibition, pending checks, unknown status,
  or confirmed absence, and keeps matching tooltip and accessible descriptions
  on hover and keyboard focus. Manual toggling reads and writes only
  `[DoNotDisturb] Until` in `plasmanotifyrc` (`KConfigWatcher` /
  `KConfig::Notify`) so external app or fullscreen inhibitors remain untouched,
  and delegates full rules to `kcm_notifications`.
- **Fallback notification server (opt-in, default off, top panel only):**
  enabling **Settings → Panel → Top panel → Fallback notification server**
  (`notificationFallbackEnabled`) allows one coordinator in `Punchi.Kde`
  (`NotificationFallbackServer`) to claim `org.freedesktop.Notifications`
  only after a confirmed settled absence, using
  `DontQueueService | AllowReplacement` and never replacing Plasma or another
  daemon. It supports `body` and `actions` (`persistence` only when
  **In-memory notification history** is enabled), enforces bounds (3 visible
  plain-text popups across screens, 32 live items / 256 KiB, 50 history records
  / 512 KiB, no retained images, no disk persistence), honors KDE
  `Inhibit`/`UnInhibit`/`Inhibited` with caller-scoped cookies, fails closed
  on screen lock or unknown lock state, and releases immediately on handover,
  opt-out, panel disable, or shutdown. It also resolves missing app icons from
  `KService` without replacing rejected hostile inputs, keeps floating popups
  in `PunchiBalloonSurface` balloons with keyed delegate reconciliation, shows
  a prominent left app icon, reveals compact trailing-aligned action buttons on
  hover while pausing expiration until exit/lock/DND/unmount, moves `"settings"`
  to a header configure gear, keeps `"default"` as full-card click when text is
  present, and renders inset critical (`4 px`) and linear timeout (`2 px`)
  accent bars. Both floating popups and history cards share
  `PunchiNotificationIcon` (real `32 px` app icon or deterministic initial
  monogram badge when an app sends no icon). History cards in Control Centre
  and the bell popup use borderless soft-tinted rows with a `32 px` left icon,
  softened body copy (up to 4 lines), an inset `4 px` critical urgency bar
  matching the floating balloon, and a hover/focus-revealed flat close button
  (`×`). When both fallback ownership and
  **In-memory notification history** are active and unlocked, the existing
  top-panel bell exposes a lazy-loaded `PunchiBalloonSurface` history list
  (`PunchiNotificationHistoryContent`) sized dynamically to `workArea` with
  per-item dismissal, **Clear all**, in-place `replacesId` updates, an unread
  count badge cleared on open/clear/lock, and a single 60-second timestamp
  timer active only while the balloon is open. When a popup times out,
  `resident` and non-`transient` actionable notifications leave the floating
  popup stack while staying alive for history activation (matching Plasma's
  `Globals.qml`); retained expired entries are evicted first under the 32-item
  / 256 KiB cap and cleared on dismiss or **Clear all**. Clicking a live popup
  or a live history card that declares a `"default"` action requests a Wayland
  `xdg-activation` token (`ActivationToken(id, token)`) before emitting
  `ActionInvoked(id, "default")` so KWin can raise and focus the originating
  window. Notifications carrying a sanitized `desktop-entry` hint also allow
  clicking the popup body or history card to focus an existing window via
  non-minimizing `WindowActivation::requestFocus` and, when no open window is
  found, launch the validated installed `.desktop` entry through the visible
  top-bar `applicationLauncher` (mapping background `org.kde.discover.notifier`
  to `org.kde.discover.desktop`). If neither focus nor launch succeeds, a
  click-through centered OSD (`No open window found for %1.` / `No open window
  found.`) matches the Caps/Num Lock overlay and keeps the item in history.
  Disabling the setting reverts to passive observation without restarting
  Plasma.
- Standard WPA/PSK/SAE passphrase connections use NetworkManager's
  `AddAndActivateConnection` D-Bus flow via `WifiConnector` (honoring the
  card's **Auto-connect** toggle without claiming secret-agent ownership), while
  enterprise EAP/802.1X connections and advanced profile editing remain
  delegated to `kcm_networkmanagement`. The scanner runs only while the detail is
  open.
- The no-scanner and unavailable-provider fallbacks are covered by injected
  provider tests; they have not been exercised on a Debian 13 machine. Debian 13
  carries Quickshell 0.3.0, whose Networking API is not validated by this
  project's Fedora 0.2.1 test graph.
- Playback uses the session MPRIS list, not the dock's app-scoped adapter. With
  several players it prefers one that is playing, otherwise the first
  controllable player; artwork, seeking and playlist selection are not part of
  the row. The media section is absent when no player exists.
- The removable-storage section is absent when no drive exists; an empty card is
  never reserved for media or storage.
- Brightness comes from PowerDevil; Punchi never writes `/sys/class/backlight`.
  An external display appears only when PowerDevil reports a controllable range
  for it, and a session without PowerDevil disables the row.
- The **Audio equalizer (6 bands)** requires PipeWire with
  `libpipewire-module-filter-chain` and WirePlumber smart-filter routing on
  bare-metal Linux. In virtual machines (detected via
  `org.freedesktop.systemd1.Manager.Virtualization` and DMI fallback) or
  unsupported audio setups, the switch in **Settings → Panel → Clock &
  Dashboard** stays visible and disabled with an explanatory notice, and the
  Media tab stays clean. On Bluetooth headsets switching from A2DP stereo to
  HFP/HSP call mode, or on mono, multi-channel surround, IEC958 passthrough, or
  when an external equalizer (such as EasyEffects or JamesDSP) is already
  active, Punchi pauses or blocks its own equalizer cleanly with an inline
  notice without altering third-party configuration. Quantitative 48 kHz
  post-EQ routing and headroom math were verified on an isolated PipeWire null
  sink; live Bluetooth A2DP/HFP listening and multi-device hardware switching
  remain manual session checks.
- Physical USB removal, real Bluetooth pairing, live `StatusNotifierItem`
  apps, live NetworkManager WPA joins, live PipeWire app-name attribution and
  a physical audio-device swap are not automated by the headless test suite (they
  use injected QtTest doubles, mock D-Bus fixtures and synthetic `DBusMenu`
  payloads; visual inspection in a live Plasma/KWin Wayland session remains
  separate). Hardware block, adapter absence and adapter power are observed
  through the providers.
- The bar coexists with the running Plasma panel on the tested session, which is
  not at the top edge; a Plasma panel at the top edge and multi-screen hot-plug
  remain manual session observations, not claimed here.
- The control-centre popup is clamped to the Punchi top-panel anchor and the
  Punchi dock's exclusive zone. A reserve owned by another Plasma panel is not
  exposed by the Wayland client API; a session with such a panel remains a
  manual visual and click-through check.
- A plain fullscreen window covered the screen and KWin hid the bar; a maximized
  window started below the reserved band. Video, presentation and multi-screen
  fullscreen paths remain unvalidated.

## Validation

The behavior is covered by QML tests for the bar, menu, calendar and every quick
control, by the adapter contract probe and by a real-compositor session probe
that mounts the bar, checks one surface per screen with its exclusive zone, and
verifies that disabling the switch releases it. Screen capture, theme and
physical-device checks are recorded in the private development record. The
captures use the system Qt Quick Controls style, not an offscreen substitute.
Brightness is validated against the live PowerDevil service read-only; a provider
write and a physical sweep confirmed the native path. Playback is covered by QML
doubles and by two owned MPRIS players on a private bus, where the playing player
wins and only its announced commands are dispatched. The compact card is covered
by QML for section order, conditional media/storage, a 760 px window, Escape,
outside press and focus restore; light, high-DPI and temporary Breeze Dark captures
were inspected. The Wi-Fi detail is covered by QML for the scanner lifecycle,
ordering, signal and security rows, late device arrival, the scan action and the
empty/scanning states; a real-session probe confirmed the live list and that the
scanner stops when the detail closes. The control-centre modes are covered by a pure QML geometry test,
the settings/profile tests and the bar/controls tests (Small one column,
Medium/Large two columns, Full fill, Custom 75/100/150); the real-compositor probe
opens each mode and checks its popup width, anchor and usable bottom edge. The
menu button is covered by QML for chooser cancel/accept/default, the unavailable
icon fallback, show-text on/off with retained custom text, blank-text fallback,
long-text elision on a narrow bar, keyboard opening and focus return; the
real-compositor probe applies icon/text/show-text live and reports the button
label, width and accessible name. The selector/switch/slider keyboard and
accessibility path is covered offscreen; a manual visual review of the settings
card, the icon chooser and the popup remains. A real-player and real-drive capture, real KWin input injection,
maximized/fullscreen and multi-output remain pending. The
session evidence comes from one Fedora 45 machine with Plasma/KWin 6.8.3, KF6
6.32.0 and Quickshell 0.2.1; it is an observation, not a new compatibility row.

## Related pages

- [Settings](../configuration/settings.md#categories): the **Panel** switch and its
  first-run default.
- [Desktop integration](desktop-integration.md): coexistence with Plasma.

### Peek at Desktop and workspace previews

Control Centre includes **Peek at Desktop** with the desktop icon from the
active KDE icon theme. It temporarily moves windows aside through KWin.
Activate **Stop Peeking at Desktop** to bring the windows back.
The top bar stays available during Peek.
Use **Panel entries** to place a shortcut at the far right of the panel. That
position stays fixed in both clock alignments.

The Clock Balloon's **Desktops** tab lays out virtual desktops in a horizontal
strip (with page dots, previous/next buttons, wheel paging, and auto-scroll to
newly added desktops beyond 4 desktops), shows window geometry
outlines and open/minimized counts per card, lists open and minimized windows in
a hover tooltip and in an interactive window list below the strip (clicking a
window activates or restores it), and provides header shortcuts for KWin
**Overview**, **Cube** (when enabled in `kwinrc`), creating desktops, and
opening KDE's Virtual Desktops settings (`kcm_kwin_virtualdesktops`). Desktops
remain switchable when preview data is unavailable.

## Panel entries and centre access

The top-panel system-tray / quick-controls module uses KDE's native
[`plasma-workspace`](https://invent.kde.org/plasma/plasma-workspace) repository
as a design and capability reference (specifically and only for this module),
while keeping Plasma's own tray (`org.kde.StatusNotifierWatcher`), panels,
notifications and polkit untouched.

### Third-party tray strip

**Settings → Panel → System tray** includes a **Show third-party system tray apps** switch
(`topBarThirdPartyTrayEnabled`, **on by default**). When enabled:

- `SystemTrayHostControl` connects strictly as a passive SNI host
  (`org.kde.StatusNotifierHost-<pid>`) registered with `kded6`'s existing
  `org.kde.StatusNotifierWatcher`. It never claims `StatusNotifierWatcher`
  ownership and never starts or replaces Plasma's tray.
- Built-in KDE/Plasma status items (such as Klipper, Network, Bluetooth, Audio,
  Battery, Keyboard/Input, or Print Manager) stay filtered out so duplicate
  system indicators do not compete with Quick controls. A narrow ID exception
  (`org.kde.DiscoverNotifier` and its localized-prefix form
  `<label>_org.kde.DiscoverNotifier`) admits KDE's native Discover updates
  notifier. `SystemTrayHostControl` keeps `Active`/`NeedsAttention` items in
  `items` and exposes all admitted items (including `Passive` background apps)
  through `allItems` so they remain reachable without cluttering the bar.
- **Hidden tray icons popup and per-application visibility:** `PunchiTopBarTrayStrip`
  partitions admitted apps using saved per-application policies
  (`topBarTrayItemModes` in `PunchiShellSettings`, configured under
  **Settings → Panel → System tray → Third-party applications**):
  - **Automatic** (default): with accordion mode enabled, both `Active` and
    `Passive` apps appear in the expandable group. Without it, active apps
    stay on the bar and passive apps move to the hidden-icons popup.
    `NeedsAttention` temporarily promotes automatic apps to the fixed bar.
  - **Always show**: pinned to the top bar even while `Passive`.
  - **Always hidden**: kept inside the hidden-icons overflow popup; if a hidden
    item enters `NeedsAttention`, the chevron displays an accent indicator dot.
- When one or more tray items belong in the hidden-icons popup, an overflow chevron
  button (`topBarTrayOverflowButton`) appears beside the tray strip. Clicking it
  opens a lazy-loaded `PunchiTopBarPopup` (`topBarTrayOverflowPopup`) listing
  those apps with full left-click activation, middle-click `SecondaryActivate`,
  wheel `Scroll`, right-click `com.canonical.dbusmenu` (anchored cleanly to the
  chevron), and a one-click pin button to promote an app to **Always show**.
- Remaining third-party desktop apps (for example Steam, Discord, ChatGPT or
  Electron apps) appear alongside Discover next to the right-side triggers. On
  Fedora 45 Plasma Wayland, live registration of
  `Notificador de Discover_org.kde.DiscoverNotifier` (`Active`, `update-high`
  icon, tooltip, and 5-row DBusMenu) was verified passively through
  `SystemTrayHostControl` without claiming watcher ownership;
  `Active`/`NeedsAttention`/`Passive` transitions, `allItems` passive-menu
  support, hidden overflow partitioning, per-app visibility persistence, and the
  `topBarThirdPartyTrayEnabled` switch are covered by `system_tray_host`,
  `ClockBalloon`, `PunchiProfileDocument`, and `Settings` tests.
- Theme icons, attention icons, overlays and `IconPixmap` bitmaps are
  supported. Animated icons update their existing button. The tooltip follows
  the app's title and text, including elapsed time when supplied.
- Left click activates the app or opens its menu for a menu-only item. For
  Spectacle's recording indicator, activation requests that Spectacle finish
  the recording. Middle click sends `SecondaryActivate` and the wheel sends
  `Scroll`.
- Right click loads the app's exported `com.canonical.dbusmenu` in a balloon
  anchored to the button. Menus retain separators, disabled headers,
  check/radio states and nested submenus. A layout with no enabled actions or
  submenus is skipped. Items without an exported menu receive `ContextMenu`.

Settings → Panel → System tray → System indicators selects where each supported entry appears.
**Automatic** shows a panel indicator when its native provider reports relevance.
**Always show** keeps its indicator in the panel. **Only in control centre**
removes the panel indicator while keeping the function accessible in the centre.
**Power and battery** has a fixed indicator. For **Clipboard**, use **Hidden**
to remove the panel shortcut.
Automatic media placement keeps one visible access when the indicator fits.
Wi-Fi, Bluetooth, brightness and volume keep their centre controls.
**Show all indicators** promotes entries without overwriting saved modes.

Wi-Fi, Bluetooth, Do Not Disturb, brightness, volume, media, removable storage
and Power and battery share the existing native providers. Panel indicators open
their own balloon anchored to the clicked icon. In the Control Centre, the
**Do Not Disturb** tile toggles manual Do Not Disturb in place. Right-click
the tile or press the menu key to open its details and KDE settings. Its
legacy panel placement remains readable in saved profiles. **Storage** opens
its drawer in the centre.
Brightness and volume retain their direct bands.
Entry balloon viewports fill the available width so loaded controls remain
visible and clickable. A selected popup suppresses competing panel hover fills;
keyboard focus keeps its own outline. Centre tiles paint one accessible label.

Clipboard has a configurable panel indicator. It delegates to
the running Klipper service's native popup, retaining KDE's history, image
previews, search and actions. KDE controls this popup's position and dismissal;
it is not embedded in a Punchi balloon. Automatic shows the indicator while
Klipper is available. Choose **Hidden** to hide the indicator.

**Keyboard layout** has a configurable panel indicator (`panelIndicator-keyboard`)
backed natively by KWin's `org.kde.keyboard` (`/Layouts`,
`org.kde.KeyboardLayouts`) D-Bus service through `KeyboardLayoutControl`,
`PunchiKeyboardLayoutAdapter`, and `PunchiKeyboardLayoutService` (no shell
calls). **Automatic** shows the short-code badge (such as `LATAM` or `US`) while
two or more layouts are configured and hides it for a single-layout session;
**Always show** keeps the badge visible even with one layout; **Hidden** removes
it from the bar. Left-clicking opens a balloon listing all configured layouts
plus **Configure Keyboard…** (`kcm_keyboard`); middle-clicking or scrolling the
wheel over the badge cycles to the next or previous layout directly.

**KDE Connect** has a configurable panel indicator (`panelIndicator-kdeconnect`)
backed natively by `org.kde.kdeconnect` (`/modules/kdeconnect`) through
`KdeConnectControl`, `PunchiKdeConnectAdapter`, and `PunchiKdeConnectService`
(no shell calls). **Automatic** shows the indicator while at least one paired
device is reachable and stays hidden when no device is connected or `kdeconnectd`
is absent; **Always show** keeps it visible whenever the daemon is running;
**Hidden** removes it from the bar. Left-clicking opens a balloon listing paired
devices with reachability, live battery charge/charging status, **Browse files**
(SFTP via `startBrowsing`), **Send ping**, **Find device (ring)**, and direct
launch of `kdeconnect-app`.

**Plasma Vault** has a configurable panel indicator (`panelIndicator-vault`)
backed natively by `kded6`'s `org.kde.plasmavault` (`/modules/plasmavault`)
D-Bus service through `PlasmaVaultControl`, `PunchiPlasmaVaultAdapter`, and
`PunchiPlasmaVaultService` (no shell calls, no password handling in Punchi).
**Automatic** shows the indicator while at least one encrypted vault is
configured (switching from `plasmavault-symbolic` to `folder-unlocked-symbolic`
while any vault is unlocked) and stays hidden when no vaults exist or the
service is absent; **Always show** keeps it visible while `org.kde.plasmavault`
is running so new vaults can be created directly from the bar; **Hidden**
removes it. Left-clicking opens a balloon listing each vault with lock status,
**Unlock / Lock**, **Open in file manager**, **Configure**, **Lock all**,
**Import existing vault**, and **Create new vault**, delegating every prompt
and encryption backend (`cryfs`/`gocryptfs`) to KDE's `kded6` daemon.

**Camera** has a configurable privacy indicator (`panelIndicator-camera`)
backed passively by PipeWire's `pw_registry` metadata (`Video/Source` hardware
nodes and `Stream/Input/Video` client nodes, excluding screen captures with
`media.role=Screen`) through `CameraMonitorControl`,
`PunchiCameraMonitorAdapter`, and `PunchiCameraMonitorService`. It never opens
camera hardware or captures video frames. **Automatic** stays hidden while all
cameras are idle/suspended and lights up (`camera-on-symbolic` in the theme's
alert color) the moment any camera enters `RUNNING`; **Always show** keeps an
idle `camera-off-symbolic` indicator visible while PipeWire is available;
**Hidden** removes it. Left-clicking opens a balloon listing detected cameras,
live in-use/standby status, and active applications using video capture.

**Printers** has a configurable indicator (`panelIndicator-printers`) backed by
CUPS/IPP through `PrinterControl`, `PunchiPrinterAdapter`, and
`PunchiPrinterService`. It loads `libcups.so.2` at runtime (no build-time
`cups-devel` dependency) and queries `/run/cups/cups.sock` off the UI thread
only while active. **Automatic** stays hidden when CUPS is unavailable or no
printers are configured and appears once printers or active jobs exist
(highlighting printing jobs and printer errors); **Always show** pins it so
**Printers Settings** (`kcm_printer_manager`) remains reachable; **Hidden**
removes it. Left-clicking opens a status balloon listing configured printers,
active print jobs with **Cancel job**, and links to **Print Queue**
(`plasma-print-queue`) and **Printers Settings** (`kcm_printer_manager`).

**Keyboard locks & input** has a configurable indicator
(`panelIndicator-keylocks`) and transient on-screen alert
(`PunchiTopBarKeyLockOsd`) backed passively by `/sys/class/leds/*::capslock`
and `*::numlock` through `KeyboardLocksControl`, `PunchiKeyboardLocksAdapter`,
and `PunchiKeyboardLocksService` (no keyboard grab or elevated privileges). It
also checks passively whether `org.fcitx.Fcitx5` or `org.freedesktop.IBus` is
registered on the session bus without activating any daemon.
**Automatic (on-screen alert)** keeps the top panel clean (no permanent `NUM`
or `CAPS` badge) and displays a brief centered click-through KDE symbolic OSD
(`input-caps-on-symbolic` / `input-num-on`, unloaded after fading out) whenever
Caps Lock or Num Lock toggles; **Show in panel** additionally pins an icon-only
symbolic panel button (`input-caps-on-symbolic` when Caps Lock is on,
`input-keyboard-symbolic` otherwise); **Hidden** disables both the panel icon
and the on-screen alert. Left-clicking the panel button opens a balloon with
live **Caps Lock** / **Num Lock** chips, running input-method status, and
launchers for **Input Method Settings** (`fcitx5-configtool` / `ibus-setup`),
**Accessibility & Dwell Clicking** (`kcm_access`), and **Keyboard Settings**
(`kcm_keyboard`).

**Clipboard privacy.** Punchi checks Klipper's availability and opens its popup
through the local D-Bus session. Klipper retains ownership of clipboard access,
history and settings. Punchi's Klipper integration does not read, copy, store or
log clipboard contents. It collects no telemetry, makes no network requests and
sends no clipboard data to external services. Native popup placement and physical
activation still require session acceptance.

The **Notifications** bell opens Plasma's own history at the native widget.
It is available when exactly one Notifications widget has a registered
activation shortcut. Punchi leaves the shortcut and the user's notification
settings in KDE. The bell opens history without changing Do Not Disturb.
Unread counts and history management remain in Plasma's history view.
Use **Hidden** in Panel entries to hide the Punchi bell.

The Wi-Fi indicator reads the connected network's live signal strength and uses
KDE's 0/20/40/60/80/100 icon levels. Off, disconnected and connected states stay
distinct; reading strength never changes the radio. Bluetooth distinguishes an
inactive adapter, an operational radio and connected devices. All panel icons
use native symbolic theme names and Kirigami palette colors, with live color
bindings rather than embedded light/dark artwork. The storage entry uses KDE's
generic device-notifier-symbolic indicator. Clipboard uses `klipper-symbolic`,
matching Plasma's runtime tray icon rather than the generic Paste action. It keeps
the shared icon size and native theme/palette resolution; intrinsic glyph margins
are not normalized by enlarging or shrinking individual indicators.
Media uses playback status icons
(playing, paused or stopped), keeping them distinct from the Play/Pause actions.

## Media and Notifications designs

**A · Media** and **B · Notifications** (stored under the existing
`controlCenterLayout: "split"` key for profile compatibility) remain independent
of size and panel placement. In **Automatic** placement, Design A keeps Media
(MPRIS) inside Control centre (hiding it from the top bar) while notifications
stay on the top-bar bell; Design B hides Media and the standalone bell from
Control centre / top bar respectively, placing Media on the top bar when active
and embedding the shared `PunchiNotificationHistoryContent` list vertically
below the sliders (with the unread badge on the Control centre trigger).
Design B includes a KDE `kcm_notifications` settings button, an explicit
**Show notifications here** button when notifications are not yet enabled in
Punchi, and a plain-language notice (without a button) when enabled in Punchi
while KDE Plasma is still showing notifications.
Both designs share providers, native settings destinations and reduced motion.
Wi-Fi scanning belongs to the active connectivity detail and stops on popup
switch, close or teardown. Escape and explicit trigger close remain available.

## Sound detail and volume indicator

The volume panel indicator opens Devices and Applications tabs. Devices lists
native output and input devices with default selection, independent volume/mute
and KDE's device options. Applications lists playback and recording streams with
independent controls and native routing options. Lists use the installed
plasma-pa models and filters, keep inactive/virtual devices filtered as KDE does,
and virtualize delegates. Models load only while the sound detail is mounted.
The compact centre band still controls the default output. Device/application
switches keep the detail height stable. Empty lists show a status label. Rejected
volume changes restore the confirmed value, and an ongoing drag cannot transfer
to a recycled row's new target. An open native options menu keeps its original
target until dismissed.

The eye action in the compact band and sound detail reads and changes Plasma's
shared VolumeOsd preference; it controls Plasma's floating volume indicator,
including multimedia-key changes. It persists in plasmaparc, respects immutable
configuration and follows notified external changes. Raise maximum volume uses
Plasma's RaiseMaximumVolume preference and the installed native volume range.
No preference changes on opening the view. These settings are explicit user
choices rather than temporary overrides restored on Punchi shutdown.

Component tests use fake devices/streams and isolated preference files. A
read-only session probe loaded the native models and `MicrophoneTest`; actual
device switching, per-application routing, audible feedback and live hardware
microphone capture/playback need physical acceptance. Empty and unavailable tabs
keep the tab bar and maximum-volume control in place, with a centered status in
the reserved content area; provider recovery restores the native lists
reactively. Input device rows expose an explicit microphone test action that
reveals an inline level bar alongside Record/Stop, Play/Stop and Clear controls;
switching tabs, removing the tested device, deactivating the sound detail or
closing the panel stops and releases any active recording or playback streams,
while the native sound settings destination remains accessible.


## MPRIS card

Media uses square artwork supplied by the player, a themed fallback, readable
track/player/artist metadata and a primary Play/Pause control. The native
capabilities gate transport and seeking. Elapsed time, duration and position use
MPRIS seconds; unknown duration does not produce a fictitious progress bar.
Seeking captures the player and track identity, so a change during a drag cannot
seek the new track accidentally. Only visible consumers of a playing track with
known duration enable shared one-second position monitoring; hidden cards stop requesting artwork. Reduced motion settles the primary control's shape immediately.

Automatic placement is temporarily exclusive only for the expandable Media card:
its centre card and empty secondary column are omitted while the media indicator is
visible in the bar and return when it overflows or stops playing. Pinned
control-centre action tiles (Do Not Disturb, storage, Clipboard and Power and
battery) remain anchored in Control Centre even while their active indicator is
shown on the panel bar, unless explicitly disabled. Explicit control-centre
overrides (`shown` and `showAll`, unless `disabled`) retain the secondary media
column when media is forced. The four continuous Wi-Fi/Bluetooth/brightness/volume
controls retain their current policy. Focus on unaffected controls is preserved
when contextual placement changes.

The supplied local demo informs hierarchy and transport emphasis. The native
progress slider retains its handle, keyboard input and guarded seeking. Its
elapsed portion displays a decorative traveling wave while playing; paused,
hidden and reduced-motion cards stop that animation. The remaining track stays
flat. This traveling MPRIS wave is decorative (the real 24-band PipeWire monitor
spectrum lives separately in **Clock Balloon → Media** and stays dormant unless
that tab is open and playing). One render-thread translation moves bounded static
geometry, without per-frame provider calls. Native playback/seek dispatch is covered
using an owned MPRIS server; physical player and multi-output acceptance remain
separate from fake-provider visual checks.

## Keep open

The control-centre header offers an icon-only **Keep open** pin toggle (with
tooltip and accessible name) beside a **Control centre settings** gear button in
both designs. It is off by default and persists independently of the layout.
When enabled, outside presses and activation of another window leave the centre
open. Escape within the centre, the settings gear button and switching to
another panel popup still close it. Menu and calendar retain their usual
outside-click and deactivation policy. Turning Keep open off while another
window is active closes the centre without reclaiming focus.
