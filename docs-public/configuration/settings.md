# Settings

The settings window is composed of a bounded category sidebar and a page per
category. **Apply** saves pending changes, **Accept** saves and closes, and
**Close** discards them. **Dock → Size**, **Dock → Magnification**,
and **Dock → Edge distance** preview on the dock while the window is open;
hover the dock to check the pending zoom. The preview is not saved:
**Apply/Accept** commits it and **Close/Escape** restores the saved appearance.

## Categories

| Category | Holds |
| --- | --- |
| **Items** | The pinned item list, Add Item, ordering, item configuration and removal |
| **General** | Startup, interface language, shared system updates, audio popup warnings and animations |
| **Dock** | Dock edge, distance from edge, visibility mode, icon size, magnification, window previews, recent applications and placement |
| **Windows** | Minimize effect selection (`owned-settings.json` recovery), Punchi Radial window switcher, and KWin's native tiling editor |
| **Popups** | Popup size, height and icon size for the folder presentations, and the Fan shape |
| **Menu** | Search button and session controls (Normal or Compact), session controls toggle (Compact mode), blur, opacity, icon size, labels, distribution name, order, scroll bar, close-button corner or hidden, hover animation, dock-over-menu, dock menu button, the right-click menu text shadow and the global menu shortcut |
| **Panel** | Four tabs organizing top-panel chrome and placement (**Top panel**), built-in indicators and third-party tray apps (**System tray**), control-centre layout/size and quick launch apps (**Control centre**), and clock formats, standby pills, weather, power-profile colors, media layout, spectrum and PunchiSound (**Clock & Dashboard**) |
| **Profile** | Portable profile export and import with preview |
| **About** | Application version, website and issue links, license, authors and the **Made with love** dedication |

**Items** lists the pinned projection. **Add Item** opens a type selector for
applications, folder containers and Trash. Application search and selection never
launch an application; only accepting the modal adds it to the pending draft.
Removing a user folder removes its descriptor, never the directory or its
contents. Up/down keyboard navigation selects list entries, and action activation
changes the pending draft.

**General → Language** selects the interface language (`Automatic` by default,
`English`, or any discovered catalog such as `Español (Latam)`, `Português (Brasil)`,
or `Deutsch`). In `Automatic` mode, regional variants such as `es_CL`, `es_AR`,
`es_MX`, `es_ES`, and `es_419` resolve to the single universal Spanish catalog
(`punchi_es.qm`); `de_DE`, `de_AT`, and `de_CH` resolve to `punchi_de.qm`; and
`pt_BR` resolves to `punchi_pt_BR.qm`, falling back to English when no catalog
matches. Changes apply live without a restart.

**Dock → Window previews** chooses *Expand width and height* (default),
*Expand width only*, or *Off* to disable in-dock window previews. The choice
applies live and is saved with the profile; see
[Applications and windows](../features/applications-and-windows.md#window-previews).

**Windows** opens KWin's native tiling editor — the same editor the `Edit Tiles`
global shortcut (`Meta+T` by default) opens — through KGlobalAccel. In that editor
you can split, move or remove custom tiles and choose the direction and place of
each one. The button is disabled while KWin or the action is unavailable. KWin
owns the layout, spacing and persistence of everything changed in that editor;
this page writes no tiling setting for tiling itself. The **Minimizing** card
defaults to **Follow KDE** (leaving `kwinrc` untouched) and lets you save a
preferred KWin minimize effect within `exclusiveGroup=minimize` via **Apply**;
Punchi reapplies your saved choice on startup, recording original values in
`owned-settings.json` so they are restored on clean shutdown, when switching
back to **Follow KDE**, and via `scripts-user/restore-kde.sh`.

The **Window switcher** card exposes the opt-in **Use Punchi Radial** toggle,
staged in the Settings draft until **Apply** or **Accept** (reverted on
**Cancel**). It shows the active KWin switcher style and provides **Restore KDE
default** when Punchi Radial was selected outside Punchi without a recovery
snapshot. When Punchi Radial is active or staged, the card loads ring-behavior
previews and visual controls (ring size, 6/8/10 windows per page, icon
animation, center label/dots visibility, and page/center transition toggles)
synced to KWin via the standalone `radial-switcher.conf` INI projection. A
permanent inline notice below the ring-behavior description explains that if
the changes do not appear when reopening the switcher, the user should save
work and may need to sign out and back in; it remains visible with Punchi
disabled and when the optional cards are absent. The compact **Keyboard
shortcuts** row summarises the first valid forward binding, keeps the gear to
open KWin's native Task Switcher module (`kcm_kwintabbox`) via **Configure in
KDE**, and expands the four main actions on demand. Each complete combination
is enclosed in a passive theme capsule with a localized **or** between groups;
when a visible row has several combinations, a short helper explains that any
one of them works. **Alternative switcher shortcuts** is nested and preserves
its own state while the parent folds, and **KDE switcher behavior** is an
independent sibling showing observed `[TabBox]` settings as label/value pairs.
Explicitly unassigned actions read **Not assigned**; missing, unavailable,
malformed or contradictory readings read **Unavailable**. KDE owns editing and
conflict resolution; Punchi only reads and refreshes them, leaving the Settings
draft unchanged. Resetting defaults restores only Punchi's visual preferences
and never changes the active KWin switcher.

**Popups** applies size, height and icon size to the folder containers. The grid,
the list/detail rows and the fan keep independent glyph sizes. The **Fan** card
sets the maximum items (3 to 12), the curve angle (−3° to 3° per item: negative
leans left, 0° is straight) and the animation speed (50 % to 200 %) of every fan,
recent applications included.

**Menu** changes apply to the open fullscreen menu without a restart. See
[PunchiMenu](../features/punchimenu.md#settings).

**Panel** is organized into four tabs:

- **Top panel**: enables the optional top bar and configures height, icon size,
  visibility, staying over Punchi Menu, opacity, floating mode, **Attach on
  window contact**, the **Menu button** (theme icon picker, default restore,
  label toggle, and one-line custom text whose value is retained when hidden;
  see [Menu button](../features/top-panel.md#menu-button)), and **Screens and
  desktops** placement.
- **System tray**: groups built-in **System indicators** (**Show all** and
  per-entry placement selectors with theme-tinted symbolic icons aligned in a
  shared column for Wi-Fi, Bluetooth, Brightness, Volume, Media,
  Removable storage, Clipboard, Keyboard layout, Keyboard locks & input, KDE Connect, Plasma Vault, Camera, Printers, Notifications, and
  Peek at Desktop) alongside **Third-party applications** (**Show third-party
  system tray apps**, the live dynamic list of registered SNI apps with their
  icons and `Automatic` / `Always show` / `Always hidden` selectors persisted in
  `topBarTrayItemModes`, and **Reset all to automatic**).
- **Control centre**: chooses **A · Media** or **B · Notifications** design (stored as `compact` / `split` for profile compatibility, with a live schematic
  preview), size profiles (`Auto`, `Small`, `Medium`, `Large`, `Full height`)
  plus a **Custom** switch and `75–150 %` width slider (older profiles storing
  only the numeric percentage open as Custom with that value; see
  [Top panel](../features/top-panel.md#control-centre-size)), and pinned **Quick
  launch apps**.
- **Clock & Dashboard**: **Clock** configures independent time and date formats
  with a fixed-sample preview (see [Clock formats](../features/top-panel.md#clock-formats)),
  centered **Clock Well** vs right alignment, 4-tab **Dashboard balloon** vs
  **Compact calendar**, and all three standby clock pills (**Weather**, **CPU**,
  and **Media equalizer**). **Dashboard & Media** configures the weather
  temperature unit, active **Power profile** tint colors, **Media artwork
  style**, offline **Calendar** public holidays (`KF6::Holidays`, region
  auto-detected or manually selected), and the **Audio spectrum in Media tab** and **Multicolor audio
  spectrum** switches (with the explanatory note that the PipeWire audio monitor
  is capture-only and does not activate any microphone).

In **Panel → Clock & Dashboard → Dashboard & Media → Performance alerts**,
choose a sensor and use **Default**, **Custom** or **Off**. In **Custom**,
drag the sliders or use the arrow keys. The three levels share one scale
and stay in ascending order. The short ticks mark the ends and the other
thresholds. The taller tick marks the recommended value. Select its label
or use the undo button to restore it when it fits between its neighbours.
The three display
thresholds in ascending order are Attention, Warning and Critical.

| Sensor | Attention | Warning | Critical |
|---|---:|---:|---:|
| CPU temperature | 75 °C | 85 °C | 95 °C |
| GPU temperature | 70 °C | 80 °C | 90 °C |
| RAM usage | 75% | 85% | 95% |
| Root filesystem space used | 80% | 90% | 95% |

These are visual preferences. Hardware thermal limits vary by model. The
settings leave cooling, power profiles and hardware protection unchanged.
Ordinary alerts require two seconds of sustained readings. A critical
reading is shown immediately. Recovery uses a margin of two degrees or two
percentage points. Missing readings clear the corresponding alert.
**Animate critical alerts** controls the pulse independently of the tint.

In **Panel → Clock & Dashboard → Media**, choose the player layout and artwork
style, show or hide the equalizer, and select its color style. Expand **Advanced
audio** for listening precautions and processing details. To adjust the six
bands, sound mode and intensity, open the clock’s **Media** tab.
**General → Notices and warnings → Show audio popup warnings** controls
first-use and above-100% notices independently of the audio effect.
See [PunchiSound and the media player](../features/top-panel.md#clock-well--telemetry-balloon).

**Profile** exports the pending values and previews an import before it replaces
the draft. See [Profiles](profiles.md).

**About** shows the version declared by this tree, the website and issue links,
the license and the authors. **Reset defaults** restores a fresh copy of
`config/PunchiDefaultProfile.js`; a first install and an explicit reset cannot
drift apart.

## First-run defaults

Without a saved file, the application uses the defaults in
`config/PunchiDefaultProfile.js`, which also supplies the first-run launcher
catalogue and the values restored by **Reset defaults**:

| Setting | Current first-run default |
|---|---|
| Surface | Bottom dock by default, 4 px off its edge; Bottom, Left or Right; the optional top panel is off |
| Pinned items, in order | Dolphin, Konsole, Home, Browser, Kate, System Settings, Discover, Gwenview, Okular, Downloads, Trash |
| Size | 100% of the theme-derived base size |
| Window previews | Enabled for a single-window launcher; both axes grow by default, width-only is the alternative |
| Pointer magnification | Enabled, with a maximum scale of 200% |
| Click bounce | Enabled |
| Minimize reaction | None; **Slow bounce** and **Lateral ripple** are opt-in |
| Screens | Every connected screen, one shared profile |
| Virtual desktops and activities | All desktops and activities |
| Visibility | Always visible (`reserve`), so an existing Plasma panel does not cover the dock |
| Reduced motion | Local override off; KDE animation preferences still apply |
| Icons | The user's icon theme, including live KDE theme-change notifications |
| Fullscreen menu | Search button and session controls: Normal, session controls shown in Compact mode, blur on, 60% background opacity, application labels on, distribution name on, alphabetical order, scroll bar off, menu over the dock, dock menu button shown, close button on the right, no global shortcut |
| Top panel | Off; when enabled, it uses the dock's screen selection and appears on every desktop and activity of those screens. Clock Well is centered with the 4-tab Balloon, CPU/Media standby pills on, Audio spectrum in Media tab and multicolor audio spectrum bars on, regional time/date formats, and the passive third-party SNI tray strip on |

These are prototype defaults, not a guarantee that every preset application is
installed. **Browser** names a role instead of an application: the item opens the
browser KDE has as the preferred handler for web links, so it follows the default
chosen in System Settings and never assumes Firefox is present.

## Persistence

Preferences persist independently of Plasma. Changing settings through Apply or
Accept persists the user's values, and later starts load them. An explicit startup
mode can override the saved visibility mode.

The current file format is version 24 and accepts versions 1 to 23 through
migration. Version 19 adds the independent clock time and date formats, so a
profile without them keeps the regional formats. Version 18 added the
fullscreen-menu presentation, so a profile without it opens in **Normal**. The
optional `topBarEnabled` and `windowPreviewGeometry` fields were added within
version 17, so their format did not change: a profile without them restores the
top panel off and the both-axis preview. The version
history, migration rules, defaults for missing fields and the portable-profile
format are documented in
[Data and settings](../architecture/data-and-settings.md#persistence).

At first start, an existing `punchi-shell.json` is migrated to the new filename
only when the new file does not exist; the original file is kept as a backup. If
both files exist, the new filename takes precedence and neither is overwritten.

## Related pages

- [Top panel](../features/top-panel.md): the optional bar, its controls and its
  limits.
- [Dock modes](dock-modes.md): placement, visibility, screens and desktops.
- [Profiles](profiles.md): export, import and preview.
- [Desktop integration](../features/desktop-integration.md): autostart and the
  owned KWin minimize effect.

## Panel entry placement

Settings → Panel → System tray → System indicators offers Automatic, Always show and Only in control
centre. These choices do not disable devices. Automatic temporarily avoids
centre duplication for media, Do Not Disturb, storage and Clipboard while the
corresponding indicator actually fits in the panel; overflow restores access.
Wi-Fi, Bluetooth, brightness and volume retain their current centre controls. Show all promotes entries to
the available panel space without overwriting stored choices. Apply updates the
live surfaces; Cancel discards the draft.
Clipboard uses the same placement choices and opens the running native Klipper
popup. Its Automatic mode follows service availability; unavailable access is
disabled.

Profiles store panelItemModes as a bounded map of auto, shown or hidden, plus
panelShowAll. Older section modes migrate shown/auto directly and disabled to
hidden (centre-only). The old fields remain readable for profile compatibility.
Format 24 preserves the Keep open preference (`controlCenterKeepOpen`)
controlled from the control-centre header.

The independent `controlCenterLayout` preset selects **A · Media** (`compact`, default) or **B · Notifications** (`split`),
with a live schematic preview using the active Kirigami palette. Size and custom
scale remain separate; narrow **B · Notifications** stacks content inline.

In **System indicators**, each entry exposes a responsive segmented selector
(**Automatic**, **Always show**, **Only in control centre**) that stacks below its
label in narrow windows. Enabling **Show all** displays an inline notice and
temporarily overrides panel placement while keeping individual selections editable.
