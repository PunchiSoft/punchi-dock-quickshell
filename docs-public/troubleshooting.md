# Troubleshooting

Known limits, expected warnings and the recovery paths that leave Plasma running.

## Known limitations

- Beta software (`0.2.0-beta.1` prepared, not yet published): behavior,
  configuration and native APIs may still change before `1.0.0`.
- Quickshell 0.3.0 logs one harmless `WARN: QSettings::value: Empty key passed`
  at startup in some distributions, including Debian 13. It appears before the shell
  loads and with an empty configuration, so this project does not produce it; it
  does not change behavior, and the full startup log keeps it for diagnosis.
- Requires KDE Plasma/KWin on Wayland. Other desktops and compositors are not
  supported. X11 is out of scope and no support work is planned. Within KDE Plasma
  the runtime limit is Quickshell: where it is available the dock is a candidate,
  and openSUSE is the case that needs an extra repository because its own
  repositories do not carry the package.
- Fedora 45 with KDE Plasma 6.8.4, KWin 6.8.4, Qt 6.12.1 and Quickshell 0.2.1 on
  Wayland is the primary validated environment. Arch Linux and Debian 13.7 KDE
  have passed build and initial-start checks; prolonged-use and full visual
  validation remain pending.
- Runtime UI catalogs cover English source strings plus Latin American Spanish
  (`es`), Brazilian Portuguese (`pt_BR`) and German (`de`);
  [README.es.md](../README.es.md) is the Spanish landing-page translation.
- Source and CMake prefix installs only; no RPM/DEB packages, tags or release
  binaries.
- Window activation, media transport and KWin cursor feedback still need broader
  real-session validation. A two-screen layout (eDP-1 + HDMI-A-1, Plasma 6.7.5)
  exercised per-screen docks, screen selection, primary fallback,
  virtual-desktop and activity filtering and shared-edge auto-hide on 2026-10-27;
  other layouts, physical hot-plug and fractional scaling remain unvalidated.

## The dock does not start

1. Read the startup log written by the menu entry:
   `${XDG_STATE_HOME:-$HOME/.local/state}/punchi-dock-quickshell/start.log`.
2. Run `./scripts-user/setup.sh --check-deps` and install what it reports.
3. Start in the foreground with `./scripts-user/start.sh` so the failure is visible
   in the terminal.
4. If a setup step failed, the assistant wrote
   `punchi-dock-quickshell-setup-*.log` under your Documents directory with the
   version, distribution, paths and captured compiler output.

## Another instance is running

Only one instance runs at a time. Starting a second one reports the active path and
the restore script that stops it. Stop the reported instance with
`./scripts-user/restore-kde.sh` before starting the other copy.

## Return to the KDE interface

`./scripts-user/restore-kde.sh` stops this project's Quickshell configuration and
restores the KWin settings the dock owns, even when the dock is already stopped.
Plasma keeps running and other Plasma configuration is untouched. See
[Desktop integration](features/desktop-integration.md).

## Punchi Radial recovery

- **Radial unavailable after an update.** Reinstall Punchi Dock and its
  bundled switcher from the same version. A modified or incomplete Radial
  package cannot be enabled through Punchi.
- **Uninstall reports `reconfigure-failed`.** Retry uninstall when KWin is
  available. Punchi keeps the switcher and recovery helper until recovery
  finishes. The previous style may already appear in KDE settings.

- **Switcher display is hidden in KDE:** Punchi never enables `ShowTabBox`
  implicitly. Turn on **Show selected window** / task switcher visualization in
  KDE System Settings (`kcm_kwintabbox`) to see the radial switcher.
- **Enabled outside Punchi:** If `punchi_radial` was chosen directly in KDE
  System Settings without a Punchi snapshot, **Settings → Windows → Window
  switcher** offers **Restore KDE default** or **Configure in KDE**.
- **Uninstall blocked while referenced:** If `[TabBoxAlternative]` or an
  unowned `[TabBox]` entry still references `punchi_radial`,
  `scripts-user/setup.sh --uninstall` keeps the installed package so KWin does
  not lose its active switcher. Choose another switcher in KDE System Settings
  and re-run uninstall. To restore an owned main selection manually, run
  `punchi-window-state --restore-radial-switcher`.
- **KWin internal window limits (Plasma/KWin 6.8.4):** KWin's internal QPA
  plugin leaves `PlatformCursor::changeCursor` unimplemented, so the compositor
  always keeps the default arrow cursor inside the switcher; Punchi never
  simulates a custom cursor in QML. KWin's `ClientModel` also exposes window
  `caption` without a separate application-name role, so only the window title
  toggle is shown in Settings while passive model support stays in place.

### An app is running but missing from Alt+Tab

**Click the app in the dock to bring its window to the front, then try
Alt+Tab again.** If the app has several windows, select the missing one
from its previews.

On KDE Plasma with Wayland, a newly opened window can start minimized
without receiving keyboard focus. This has been observed with Firefox
when switching to another app while Firefox is still starting. The dock
can show a running indicator even when KWin omits that window from the
list it sends to Punchi Radial.

In the observed case, Firefox appeared in Alt+Tab after receiving focus
once and remained listed when minimized again. The exact cause of the
startup behavior is still under investigation.

## A KDE setting changed outside the dock

A key changed outside Punchi Dock Quickshell is preserved as an external user change
and is no longer restored by the dock. See
[Native backend](architecture/native-backend.md#owned-kwin-settings).

## Expected warnings

- The `QSettings::value: Empty key passed` warning from Quickshell 0.3.0 in some
  distributions, including Debian 13, appears before `Configuration Loaded` and
  with an empty configuration. This project does not produce it.
- Mesa/Zink warnings were observed on Arch Linux with Quickshell 0.3.2.
- A timed-out session probe can pass when run alone; see
  [Compatibility](getting-started/compatibility.md#evidence-limits).

## Reporting a problem

Report security problems through [SECURITY.md](../SECURITY.md), never in a public
issue. For everything else, [SUPPORT.md](../SUPPORT.md) lists the information a
report needs: version, distribution and Plasma/KWin/Qt/Quickshell versions, the
startup log and the steps that reproduce the behavior.

## Startup lock failures

The launcher runs its lock holder with Bash, independently of the login shell.
A busy lock reports an existing or starting instance. A lock setup failure
reports its exit status and preserves the underlying error output. If no
configuration is listed by Quickshell, include the complete launcher output,
Quickshell version and login shell when reporting a startup problem.

## Missing KDE QML module

Before starting, the launcher verifies the QML modules the shell imports against
the Qt prefix Quickshell uses. When one is missing it names the module and the
package that provides it:

```text
Punchi Dock Quickshell cannot start: a required KDE QML module is missing.

  Module:  org.kde.kworkspace
  Package: plasma-workspace
  Install: sudo pacman -S --needed plasma-workspace

Run this launcher again afterwards.
```

Install the named package and start again. That notice covers the modules the
shell cannot draw without: Kirigami, Kirigami Addons, QQC2 Desktop Style and
KSvg. A missing `org.kde.kworkspace` only warns and the dock still starts, with
the session controls of the top panel and the Punchi menu disabled.
`./scripts-user/setup.sh --check-deps` lists the same modules, so a package that
is installed while its module is absent from the import path is reported there
too.

### Session controls need Plasma 6.8.3

`org.kde.kworkspace` first ships with `plasma-workspace` 6.8.3: the 6.8.2 package
installs the library headers but no QML module, so no reinstall can add it. When
the installed Plasma release predates the module, the dependency check reports
`[missing] org.kde.kworkspace (plasma-workspace, needs Plasma 6.8.3)` and does
not fail: installation continues and the dock starts without the session
controls. Upgrade Plasma to restore them.
