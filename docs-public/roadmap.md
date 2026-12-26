# Roadmap

Punchi Dock Quickshell currently focuses on a configurable dock and an optional
top panel for KDE Plasma.
The tree prepares `0.2.0-beta.1` as its first pre-release (with no published
tag or release yet), not a completed desktop shell.
Implemented behavior is documented in the [feature reference](features/README.md);
this page tracks scope and status, not behavior details.

| Stage | Scope | Status |
|---|---|---|
| 1 | Modular foundations, fixed-icon dock, safe start/restore, developer checks | Implemented; basic hover/focus reviewed by user |
| 2 | Continuous magnification, themed balloons, horizontal expansion, reduced motion | Implemented; final visual review pending |
| 3 | Configured desktop-entry launching and two-hop bounce | Implemented; manual app/visual review pending |
| 3a | Native KDE launching, startup notification, and Wayland activation | Implemented; real KWin activation and KDE cursor-feedback validation pending |
| 4a | Standalone KDE window-access validation | Diagnostic complete; compositor access unavailable |
| 4b | Four Plasma visibility modes | Implemented; manual stacking/work-area review pending |
| 4b.1 | Automatic hiding and bottom-edge reveal | Implemented; independent of window overlap |
| 4b.2 | Persistent settings, KDE application discovery, pinning and ordering | Implemented; component/runtime checks, with a known engine-reload issue in 0.1.0 |
| 4b.3 | KDE desktop actions, recent documents and Places menus | Implemented; desktop/theme visual validation remains separate |
| 4b.4 | Running-application indicators through a dedicated KDE backend | Implemented; isolated/headless validation complete, physical KWin checks pending |
| 4c | Native filtered geometry and window dodge | Implemented; isolated validation, real KWin geometry/shortcut checks pending |
| 4d | Activate existing windows; minimize an active window on click | Implemented; isolated validation, physical KWin checks pending |
| 4e | Startup coordination, window cycling, running unpinned apps, middle-click New Window | Implemented; isolated validation, physical KWin checks pending |
| 4f | One dock per screen, shared services, screen/virtual-desktop/activity visibility and internal-edge handling | Implemented; two-screen IPC validation, physical hot-plug and visual review pending |
| 5 | Optional top panel: switch, profile field, one mounted bar per selected screen, Punchi menu, KRunner, clock and calendar | Implemented; real-compositor mount and reservation observed, physical device checks pending |
| 5a | Top panel quick controls: volume/mute, Wi-Fi, Bluetooth and removable storage, with KDE settings as complementary access | Implemented; physical USB removal and Bluetooth pairing pending |
| 5b | Top-panel brightness through PowerDevil, with internal-display preference and read-back confirmation | Implemented; physical sweep passed at 25/40/60/18%, external/DDC displays pending |
| 5c | Top-panel **Now playing** through Quickshell's MPRIS service: playing-player preference, announced actions only, hidden without players | Implemented; two-player private-bus selection passed, visual capture with a real player pending |
| 5d | Top-panel **Do Not Disturb** status from Plasma's notification server with persistent manual toggle (`plasmanotifyrc`) and native notification settings | Implemented; real-session live Plasma `Inhibited` propagation check pending |
| 5e | Remaining top-panel controls: application global menu and desktop widgets | Planned; later phases of the top-panel plan |
| 5f | Compact grouped control centre with contextual KDE settings, quick apps, Display Configuration OSD and tested conditional media/storage sections | Implemented; dark/high-DPI captures and component close/focus tests passed; real KWin input and physical USB removal remain pending |
| 5g | Expanded Punchi menu: KDE access rows, Recent Items, System Monitor fallback and five SessionManagement actions | Local implementation validated by QML/component tests and the adapter contract; real destination/confirmation dialogs and Force Quit remain pending |
| 5h | Clock Balloon (Dashboard 3-column layout, Weather atmosphere, Performance telemetry & power profiles, Media + PipeWire spectrum, horizontal Desktops strip + wallpaper previews + window activation), Power & Battery indicator, independent Notification history bell, Control Centre **Airplane Mode** + **Wi-Fi Hotspot**, and floating panel window-contact attach | Implemented; headless CTest (`unit`\|`qml`) and Fedora 45 Wayland live session inspection complete |
| 5i | [Top-panel tray plan](#top-panel-tray-plan) | Implemented (Discover updates, hidden tray icons / per-app visibility, keyboard layout switcher, KDE Connect, Plasma Vault, Camera-in-use privacy indicator, Printers & print jobs, and Keyboard locks & input / dwell-clicking access; direct in-panel IM engine switching deferred unless requested) |

Keep each stage independently useful and reversible. Shared settings, theme,
services, and interaction primitives must be reused across modules.

Do not replace Plasma panels or session services as an incidental feature change.
Decide coexistence/replacement and validate the affected service ownership first.

The eight preset launchers are defaults. Users can discover and search installed
applications through KDE, add them to the pinned list and reorder them in settings.
Apply and Accept publish pending changes; Close discards them.

The earlier window-access diagnostic records the generic Quickshell client's
observed restriction. A dedicated backend supplies running-state indicators and a separate filtered
geometry/Showing Desktop projection for window dodge. Existing-window activation
now has a separate command domain. Physical foreground/restoration and live
geometry/shortcut behavior remain unvalidated. Task Manager configuration follows
when a real configurable option is added.

## Top-panel tray plan

### Discover updates (Implemented)

The [top-panel tray strip](features/top-panel.md#third-party-tray-strip) now
admits KDE's native Discover updates notifier (`org.kde.DiscoverNotifier` and
`<label>_org.kde.DiscoverNotifier`) through a narrow exception in `TrayParser`
while it reports `Active` or `NeedsAttention`, removing it when `Passive` or
unregistered while keeping Plasma's watcher and Punchi's dock/menu update
badges intact. Live `Active` discovery, `update-high` icon, tooltip, and 5-row
DBusMenu were verified passively on Fedora 45 Plasma Wayland; canonical and
localized IDs, `Active`/`NeedsAttention`/`Passive` transitions, unregister and
re-register, and the `topBarThirdPartyTrayEnabled` switch are covered by
`system_tray_host` and `ClockBalloon` tests. Real-click Discover activation and
live `Active → Passive` transition after applying updates remain manual desktop
checks.

### Hidden icons and per-application visibility (Implemented)

The [top-panel tray strip](features/top-panel.md#third-party-tray-strip) now
exposes `Passive` admitted SNI apps alongside `Active` and `NeedsAttention` apps
via `SystemTrayHostControl.allItems`, partitions items according to saved
per-application visibility rules (`topBarTrayItemModes`: **Automatic**, **Always
show**, or **Always hidden**), surfaces hidden/passive apps through a trailing
overflow chevron (`topBarTrayOverflowButton`) and lazy popup with full
activation, DBusMenu, scroll, and one-click pin controls, and provides a
**Third-party applications** card in **Settings → Panel → System tray**. Native
passive model exposure, hidden overflow partitioning, attention indicators,
profile validation, and Settings UI persistence are covered by
`system_tray_host`, `ClockBalloon`, `PunchiProfileDocument`, and `Settings`
tests.

### Keyboard layout indicator and switcher (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
native **Keyboard layout** entry (`panelIndicator-keyboard`) over KWin's
`org.kde.keyboard` (`/Layouts`, `org.kde.KeyboardLayouts`) D-Bus interface
(`KeyboardLayoutControl`, `PunchiKeyboardLayoutAdapter`,
`PunchiKeyboardLayoutService`, `PunchiTopBarKeyboardControl`). **Automatic**
displays the short-code badge (`LATAM`, `US`, etc.) when more than one layout is
configured, **Always show** pins it even for a single layout, and **Hidden**
removes it. Left-clicking opens the layout-selection balloon with `kcm_keyboard`
access; middle-click and wheel scroll cycle layouts directly. Covered by
`keyboard_layout_control` (private D-Bus mock), `kde_tool_launcher`,
`adapter_contract`, `PanelItems`, and `ClockBalloon` tests; input-method
switching and dwell clicking remain planned (keyboard lock indicators are
implemented below).

### KDE Connect (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
native **KDE Connect** entry (`panelIndicator-kdeconnect`) over
`org.kde.kdeconnect` (`/modules/kdeconnect`, `KdeConnectControl`,
`PunchiKdeConnectAdapter`, `PunchiKdeConnectService`,
`PunchiTopBarKdeConnectControl`). **Automatic** displays the indicator while at
least one paired device is reachable (staying hidden with zero errors when no
device is connected or `kdeconnectd` is absent), **Always show** pins it while
the daemon runs, and **Hidden** removes it. Left-clicking opens the device
balloon with live battery status, **Browse files** (`sftp.startBrowsing`),
**Send ping**, **Find device (ring)**, and direct access to `kdeconnect-app`.
Covered by `kde_connect_control` (private D-Bus mock), `adapter_contract`,
`PanelItems`, and `ClockBalloon` tests; live paired-device testing remains a
physical-device check.

### Plasma Vault (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
native **Plasma Vault** entry (`panelIndicator-vault`) over `kded6`'s
`org.kde.plasmavault` (`/modules/plasmavault`, `PlasmaVaultControl`,
`PunchiPlasmaVaultAdapter`, `PunchiPlasmaVaultService`,
`PunchiTopBarVaultControl`). **Automatic** displays the indicator while at
least one encrypted vault is configured (switching to an unlocked icon when any
vault is open and staying hidden with zero errors when none are configured),
**Always show** pins it while the daemon runs, and **Hidden** removes it.
Left-clicking opens a balloon with live vault status, **Unlock / Lock**,
**Open in file manager**, **Configure**, **Lock all**, **Import**, and **Create
new vault**, delegating all dialogs and encryption backends to KDE's `kded6`
service. Covered by `plasma_vault_control` (private D-Bus mock),
`adapter_contract`, `PanelItems`, `PanelEntriesSelector`, and `ClockBalloon`
tests.

### Camera-in-use privacy indicator (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
passive **Camera** privacy entry (`panelIndicator-camera`) backed by PipeWire's
`pw_registry` node metadata (`CameraMonitorControl`,
`PunchiCameraMonitorAdapter`, `PunchiCameraMonitorService`,
`PunchiTopBarCameraControl`, excluding `media.role=Screen` screencasts and never
opening camera hardware). **Automatic** stays hidden while all cameras are
idle/suspended and lights up (`camera-on-symbolic` in alert tint) whenever a
camera streams; **Always show** pins an idle indicator while PipeWire is
available; **Hidden** removes it. Left-clicking opens a status balloon listing
detected cameras and active client applications. Covered by
`camera_monitor_control`, `adapter_contract`, `PanelItems`,
`PanelEntriesSelector`, and `ClockBalloon` tests.

### Printers and print jobs (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
**Printers** entry (`panelIndicator-printers`) powered by CUPS/IPP via runtime
`libcups.so.2` (`PrinterControl`, `PunchiPrinterAdapter`,
`PunchiPrinterService`, `PunchiTopBarPrintersControl`, with no build-time
`cups-devel` dependency). **Automatic** stays hidden when no printers are
configured or CUPS is unavailable and surfaces once printers or active jobs
exist; **Always show** keeps **Printers Settings** reachable; **Hidden**
removes it. Left-clicking opens a status balloon with printer states, active
print jobs with **Cancel job**, and launchers for `plasma-print-queue` and
`kcm_printer_manager`. Covered by `printer_control`, `adapter_contract`,
`PanelItems`, `PanelEntriesSelector`, and `ClockBalloon` tests; live printing
and cancellation with physical hardware remain manual desktop checks.

### Keyboard locks & input (Implemented)

The [top panel](features/top-panel.md#third-party-tray-strip) now exposes a
**Keyboard locks & input** entry (`panelIndicator-keylocks`) and lazy
click-through OSD (`PunchiTopBarKeyLockOsd`) backed passively by
`/sys/class/leds/*::capslock` and `*::numlock` (`KeyboardLocksControl`,
`PunchiKeyboardLocksAdapter`, `PunchiKeyboardLocksService`,
`PunchiTopBarKeyLocksControl`) with passive `Fcitx5`/`IBus` session-bus
detection. **Automatic (on-screen alert)** keeps the panel clean and briefly
shows a centered KDE symbolic OSD (`input-caps-on-symbolic` / `input-num-on`)
on toggle; **Show in panel** pins an icon-only symbolic button; **Hidden**
disables both. Left-clicking opens live lock chips, running input-method
status, and launchers for **Input Method Settings**, **Accessibility & Dwell
Clicking** (`kcm_access`), and **Keyboard Settings** (`kcm_keyboard`). Covered
by `keyboard_locks_control`, `adapter_contract`, `PanelItems`,
`PanelEntriesSelector`, and `ClockBalloon` tests; inline IM engine switching
remains delegated to native `IBus`/`Fcitx5` tools.

### Remaining tray notes

- Direct in-panel input-method engine switching (`IBus`/`Fcitx5`) is deferred
  pending real multilingual-desktop demand; configuration stays in KDE/IM tools.
