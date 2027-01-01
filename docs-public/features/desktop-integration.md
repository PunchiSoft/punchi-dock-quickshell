# Desktop integration

Punchi Dock Quickshell runs next to Plasma, not instead of it. This page states
what the dock owns, what it changes and how those changes are reversed.

## Coexistence

- Plasma keeps running. The project does not remove panels, claim
  notification/tray/polkit ownership, replace the session or restart Plasma.
- Other Plasma configuration is untouched.
- Only one Punchi Dock Quickshell instance runs at a time across the source
  checkout and the user-local installation. Starting one while the other is
  running reports the active path and the restore script that stops it; it does
  not register a second window backend.
- The optional autostart entry is a per-user file owned by Punchi Dock Quickshell.
- Installation never uses `sudo` or writes system directories.

## Start with KDE Plasma

The **Start with KDE Plasma** switch writes or removes a Punchi-owned XDG
autostart entry. The entry takes effect at the next Plasma sign-in. An entry owned
by another tool is never overwritten or deleted. The switch is unavailable during
a trial run, whose profile Plasma never loads.

The entry is an installation-level integration: it is not part of a portable
profile export.

## KWin minimize effect

The dock context menu and **Settings → Windows → Minimizing** can select one
of KWin's minimize effects using the same shared controller. The change is
deliberately narrow:

- It happens only after an explicit user selection (defaulting to **Follow KDE**,
  which leaves `kwinrc` untouched; an explicit choice saved in the profile is
  reapplied on future Punchi starts) and only within KWin's
  minimize group, announced either as `exclusiveGroup=minimize` or as
  `X-KWin-Exclusive-Category=minimize`.
- Before the first write, the presence and boolean value of every discovered
  `Plugins/<effect>Enabled` key are recorded in the user-owned recovery record.
- Only keys whose effective values differ from the requested state are written, and
  unrelated KWin settings are preserved.
- On clean shutdown and when `scripts-user/restore-kde.sh` runs, an owned key is
  restored only if its current value still matches the last state the dock wrote.
  A key changed outside the dock is preserved as an external user change.

The recovery-record format, migration and failure behavior are documented in
[Native backend](../architecture/native-backend.md#owned-kwin-settings).

## Punchi Radial window switcher

Punchi Radial is an optional standalone `KWin/WindowSwitcher` QML package
(`kwin/punchi_radial`) hosted directly by KWin:

- It is **off by default** on a clean installation. Installing, updating,
  starting Punchi, importing a profile, or resetting visual defaults never
  replaces `Alt+Tab`.
- Enabling it from **Settings → Windows → Window switcher** stages the change
  until **Apply** or **Accept** is clicked. Only KWin's `[TabBox] LayoutName`
  key is updated; `[TabBoxAlternative]`, shortcuts, filtering, highlighting,
  delay, and display settings remain untouched.
- Its ownership record (`radial-switcher-ownership.json`, mode `0600`) is
  separate from `owned-settings.json`. Punchi Radial intentionally survives
  closing Punchi, logging out, and rebooting. Disabling it restores the
  previous style only while KWin still matches Punchi's written value; an
  external edit in System Settings wins and drops Punchi ownership.
- `scripts-user/restore-kde.sh` does not revert Punchi Radial. Uninstalling via
  `scripts-user/setup.sh --uninstall` invokes
  `punchi-window-state --restore-radial-switcher` and refuses to remove the
  package if `[TabBoxAlternative]` or an unowned `[TabBox]` selection still
  references `punchi_radial`.
- The pointer changes to a hand over a window sector, its close button or
  a row in the fallback list. The center and the space outside the ring keep
  the arrow. A stationary pointer leaves the keyboard selection in place.
- **Ring behavior** chooses the motion. **Punchi Radial** is the default:
  windows stay in place while the selection changes. **Punchi Orbit** rotates
  the ring with the keyboard or the mouse wheel, and the pointer holds the ring
  still. Both use the same KWin package. The next switcher open reads the
  choice; KWin and Plasma are not restarted. A permanent inline notice below
  the ring-behavior description explains what to do if the switcher still
  shows the previous design, and stays visible with Punchi disabled or when
  the optional cards are absent.
- **Settings → Windows → Window switcher → Keyboard shortcuts** reads the active
  KDE main and alternative shortcut profiles without editing them. The compact
  header shows the forward binding summary and the KDE gear; expanding reveals
  the four main actions as capsules around every complete combination, a helper
  when several combinations are visible, nested **Alternative switcher
  shortcuts**, and the independent **KDE switcher behavior** disclosure.
  Explicitly unassigned actions read **Not assigned**, while missing, malformed
  or contradictory readings read **Unavailable**. **Configure in KDE** opens
  KWin's native Task Switcher module without changing the Settings draft.
- If windows change order while the switcher is open, Radial refreshes the
  visible page after the move. Repeat a pending close gesture if the target
  moved during the click.
- Provenance notices appear only when a style has corroborated external
  metadata; official KDE styles and styles with insufficient metadata stay
  neutral.

## Restoring the KDE interface

`./scripts-user/restore-kde.sh` stops this project's Quickshell configuration and
runs the KWin recovery even when the dock is already stopped. It selects only this
project's configuration, restores owned KWin settings and leaves the rest of
Plasma untouched.

Uninstalling with `./scripts-user/setup.sh --uninstall` additionally removes a
Punchi-owned autostart entry, the window-state registration and the user-local
installation. It then asks once whether to keep the user's data or remove
everything. See [Install and run](../getting-started/install.md#uninstall).

## What is not owned

The dock does not implement a task manager, a polkit agent or a session manager.
Capabilities stay inside what Plasma already provides through KDE Frameworks
and supported KWin interfaces. An opt-in notification fallback server
(`NotificationFallbackServer`, enabled only via `notificationFallbackEnabled`)
and a StatusNotifierItem tray host (`SystemTrayHostControl`, inside the optional
top panel) run without replacing Plasma's own services. Features that would
require replacing a session service need a separate explicit decision and their
own validation.
