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
| 5i | [Top-panel tray plan](#top-panel-tray-plan) | Planned; Discover updates first, with the remaining tray gaps tracked separately |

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

### Discover updates

The [top-panel tray strip](features/top-panel.md#third-party-tray-strip) currently
filters the native Discover notifier even when KDE reports it as active. Punchi
already shows its own update badge on the pinned updater in the dock and in the
Discover row of the top-panel menu.

1. **Confirm the native item.** Check Discover's StatusNotifierItem ID,
   registration, status, icon, tooltip, and available actions on Plasma Wayland.
   Use the stable ID, including the observed localized-prefix form, to distinguish
   Discover updates from unrelated tray apps.
2. **Admit Discover to the existing tray model.** Add a narrow exception to the
   native filter for the Discover notifier. The proposed default is to use the
   existing tray switch and show one button per tray strip while Discover reports
   `Active` or `NeedsAttention`. Remove it when Discover becomes `Passive` or
   unregisters.
3. **Reuse the tray button.** Render Discover's icon and tooltip, update them in
   place on status and property changes, and route activation and menu requests
   through the existing tray host. KDE remains the source of the notification
   state and owns the watcher and notification server.
4. **Cover the lifecycle in tests.** Extend `system_tray_host` to check both ID
   forms, status changes, removal and re-registration, and the existing
   filtering of other Plasma items. Check the top-panel button with the tray
   enabled and disabled. Include the dock and menu update badges in the regression
   checks.
5. **Verify on Plasma Wayland and document the result.** Check that a live
   Discover update appears once per strip and that activation reaches Discover
   through its native action. Check that Plasma's own notifier keeps working,
   and confirm that the Punchi icon disappears when the live item becomes
   passive or unregisters. Record which states were verified on the desktop
   and which were covered by tests, then update the feature reference.

### Pending tray capabilities

| Area | Pending work |
|---|---|
| Devices and services | Dedicated entries for KDE Connect, printers and print jobs, Plasma Vault, and the camera-in-use indicator. |
| Keyboard and input | Current keyboard layout and layout switching, keyboard lock indicators, input-method switching, and access to dwell clicking. |
| Hidden icons and per-application visibility | A tray popup for hidden items and a saved visibility policy per application. Define and verify how automatic, always-visible, and hidden choices interact with the app's reported status. |
