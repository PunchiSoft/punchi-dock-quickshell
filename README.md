# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Punchi Dock Quickshell logo"></p>

<p align="center"><strong>An animated dock, app menu, and optional top panel for KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md)

> [!WARNING]
> **Under construction.**
>
> Punchi Dock Quickshell is still in development, and installing it is not
> recommended yet. Run `./scripts-user/setup.sh`, confirm **Check runtime and
> build dependencies** reports nothing missing, then choose
> **[3] Try it without installing**: it builds this checkout and installs
> nothing, so you can confirm the dock works on your system first.
>
> Fedora 45 (CI headless validation graph plus owner daily Wayland session on
> KDE Plasma 6.8.4, KWin 6.8.4, Qt 6.11.2 and Quickshell 0.2.1, checked
> 2026-12-14) and Fedora 44 (checked 2026-10-20) are the primary validated
> environments. Arch Linux, CachyOS and Debian 13.7 KDE have partial build and
> initial-start validation; prolonged-use and full visual validation remain
> pending. X11 is out of scope and no support work is planned. Other distributions
> and compositors are unvalidated. There is no stable release, package, support
> commitment or compatibility guarantee yet.
>
> [Validated environments](docs-public/getting-started/compatibility.md) ·
> [Known limitations](docs-public/troubleshooting.md#known-limitations)

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="The Punchi Dock Quickshell dock magnifying icons around the pointer and showing live in-dock window previews with a close button"></p>

<p align="center"><em>The dock magnifying icons around the pointer and expanding
single-window launchers into live in-dock previews on Fedora 45 with KDE Plasma
6.8.4, KWin 6.8.4 and Quickshell 0.2.1 on Wayland. The launcher set is the
maintainer's, not the first-run default.</em></p>

Punchi Dock Quickshell combines animated magnification, configurable application
launchers, a fullscreen application menu, KDE context actions and media
transport, an optional top panel with system quick controls, a settings window and
persistent preferences. It runs alongside
Plasma through reversible start and stop scripts.

It was born from the limits of
[Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
the original project and the Plasma applet that is its base. An applet lives
inside a Plasma panel and inherits the host's surface, edge and window behavior,
so the dock cannot have its own Wayland surface, choose its edge behavior in the
compositor, or keep a lifespan and input model independent from Plasma. This
project keeps that dock's visual language, magnification and launch feedback,
and rebuilds its launching, activation and compositor behavior as a standalone
Quickshell application with native KDE adapters.

**KDE Plasma/KWin is required.** Punchi Dock Quickshell is not a GNOME, XFCE,
Hyprland or generic Wayland dock. It will not run on another desktop: the setup
assistant refuses to install outside KDE Plasma on Wayland, and starting an
installed copy elsewhere names the session it found and shows a system dialog
instead of running.

**First beta, not published.** The tree declares version
**0.2.0-beta.1** for the first public release; no tag or GitHub Release exists
yet. The [changelog](CHANGELOG.md) records the prepared release and keeps new
pending work under `Unreleased`.

[Attribution](NOTICE.md) · [License](LICENSE) · [Changelog](CHANGELOG.md) ·
[Security](SECURITY.md) · [Contributing](CONTRIBUTING.md) · [Support](SUPPORT.md)

> [!NOTE]
> **Made with love, for the community.** A native port of the [Punchi Dock
> Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) plasmoid,
> built to go past what a plasmoid can do in KDE Plasma. Some say docks went out
> of fashion, like the punchi punchi; only Windows forgot about them, and Linux
> never will.
>
> **Linux for everyone!**

## What it does

- **Applications and windows:** pin and reorder launchers discovered through
  KDE, launch through KService and KIO with Wayland activation, bring an existing
  window forward or minimize an eligible active one, hover a single-window
  launcher into an in-dock preview, and reach KDE desktop actions, recent
  documents and Places from a launcher's context menu.
  [Read more](docs-public/features/applications-and-windows.md)
- **Containers:** show any local folder as Grid, List, Detail or Fan, with the
  built-in Home and Downloads containers, per-container sorting, subfolder
  browsing and an optional recent-applications container driven by KDE history.
  [Read more](docs-public/features/containers.md)
- **PunchiMenu:** a fullscreen application menu per screen with search,
  alphabetical/manual/category order, continuous scrolling, a configurable
  global shortcut, a theme-washed backdrop, an optional dock that stays over it,
  and a right-click balloon with the installed applications and dock actions.
  [Read more](docs-public/features/punchimenu.md)
- **Media and status:** MPRIS transport for the matching player, a native Trash
  item, and a Discover badge counting PackageKit, fwupd and Flatpak updates.
  [Read more](docs-public/features/media-and-updates.md)
- **Top panel:** an optional bar at the top edge with a Punchi menu, KRunner,
  a passive StatusNotifier tray strip (third-party apps plus KDE's Discover
  updates notifier), a Control Centre (Wi-Fi, Hotspot, Airplane Mode, Bluetooth,
  quick apps, dark mode, brightness, volume and MPRIS), and a Clock Balloon
  (Dashboard with weather and monthly calendar, Performance gauges, Media with a
  live PipeWire audio spectrum, and horizontal Virtual Desktops). It can reserve
  space, hide automatically, or unload completely when turned off, while Plasma
  continues to own its panels, watcher and session services.
  [Read more](docs-public/features/top-panel.md)
- **Appearance and motion:** continuous magnification, themed tooltips,
  two-hop launch feedback, bottom/left/right placement, per-screen docks and
  reduced-motion support.
  [Read more](docs-public/features/appearance-and-motion.md)
- **Desktop integration:** a settings window with pending edits, portable
  profiles, a Punchi-owned autostart switch and a KWin minimize effect whose
  original values are restored.
  [Read more](docs-public/features/desktop-integration.md)

## Screenshots

<p align="center"><img src="assets/demo/top-panel-media.webp" width="820" alt="The top panel center pill and Clock Balloon Media tab showing live PipeWire audio spectrum bars, wavy playback progress and transport controls"></p>

<p align="center"><em>The optional top panel and Clock Balloon <strong>Media</strong>
tab with its live PipeWire audio spectrum and wavy progress bar (2026-12-15
recording on Fedora 45, KDE Plasma 6.8.4, KWin 6.8.4 and Quickshell 0.2.1 on
Wayland).</em></p>

<p align="center">
  <img src="assets/screenshots/top-panel-dashboard.png" width="430" alt="Clock Balloon Dashboard tab with Fedora 45 system info, weather forecast, monthly calendar, System Status and power profile">
  <img src="assets/screenshots/top-panel-control-centre.png" width="280" alt="Top panel Control Centre with Wi-Fi, Bluetooth, quick actions, Dark mode, Brightness, Volume and MPRIS media card">
</p>

<p align="center">
  <img src="assets/screenshots/top-panel-performance.png" width="430" alt="Clock Balloon Performance tab with CPU, RAM, NVIDIA GPU and Disk gauges plus power profile controls">
  <img src="assets/screenshots/top-panel-desktops.png" width="430" alt="Clock Balloon Desktops tab showing four horizontal virtual desktops with wallpaper previews and window list">
</p>

<p align="center"><em>Top-panel popups captured on 2026-12-15 (Fedora 45, Plasma 6.8.4
Wayland): Dashboard (hostname and city blurred), Control Centre (Wi-Fi SSID
blurred), Performance and Desktops.</em></p>

<p align="center"><img src="assets/demo/menu-overview.webp" width="880" alt="The fullscreen PunchiMenu application grid opening over the desktop, scrolling through rows and filtering applications with live search"></p>

<p align="center"><em>The fullscreen PunchiMenu opening, scrolling through installed
applications and filtering with live search (2026-12-15 Fedora 45 recording; the
application set is the maintainer's).</em></p>

<p align="center"><img src="assets/demo/punchimenu-context.webp" width="640" alt="The PunchiMenu dock icon balloon listing installed applications with Remove from Dock, Show PunchiMenu and Configure PunchiDock"></p>

<p align="center"><em>Right-clicking the leading Menu icon opens a balloon with the
installed applications and the dock actions (2026-11-13 Fedora 44 recording; the
application set is the maintainer's).</em></p>

<p align="center"><img src="assets/screenshots/dock-window-preview.png" width="760" alt="Dock showing a live in-dock window thumbnail preview with its close button"></p>

<p align="center"><img src="assets/screenshots/settings-general.png" width="240" alt="General settings with size, magnification, position and recent applications"> <img src="assets/screenshots/recent-applications-grid.png" width="260" alt="Recent applications container shown as a grid of application icons"> <img src="assets/screenshots/fan-view.png" width="110" alt="Home container in the extra Fan popup mode"> <img src="assets/screenshots/context-system-settings.png" width="180" alt="Integrated native KDE menu on the System Settings dock item, like Dolphin's right-click menu"></p>

<p align="center"><em>In-dock live window preview (2026-12-15, Fedora 45 / Plasma 6.8.4)
and dock settings, containers and native KDE context menu captures (2026-11-11,
Fedora 44 / Plasma 6.8.2). The wallpaper, cursor and desktop theme are the
maintainer's; the dock and top panel follow the active Plasma theme.</em></p>

[More captures and capture notes](assets/screenshots/README.md) · [Demo recordings](assets/demo/README.md).

## Documentation

Published documentation lives in [docs-public/](docs-public/README.md). Each
feature page states whether a behavior is implemented, in development, pending
validation or planned.

| If you want to… | Read |
| --- | --- |
| Install, run, stop or uninstall | [Getting started](docs-public/getting-started/README.md) |
| Check what each capability does | [Features](docs-public/features/README.md) |
| Change settings, modes or profiles | [Configuration](docs-public/configuration/README.md) |
| Understand the code and the KDE boundary | [Architecture](docs-public/architecture/README.md) |
| Build, test and review | [Development](docs-public/development.md) |
| Diagnose a failed start or a warning | [Troubleshooting](docs-public/troubleshooting.md) |
| Check current scope | [Roadmap](docs-public/roadmap.md) |
| Prepare a release | [Versioning](docs-public/versioning.md) |

## Quick start

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

The assistant checks dependencies, builds the native components and offers to
install the runtime for the current user. Choose **Try it without installing** to
run from the checkout without installing anything. Plasma keeps running
throughout; the project never replaces panels or session services.

The dock interface ships Latin American Spanish (`es`), Brazilian Portuguese
(`pt_BR`) and German (`de`) catalogs alongside English source strings, with
automatic locale detection and live language switching. The setup menu and branch
picker share a Spanish translation.

Start the dock in the foreground with `./scripts-user/start.sh` and return to a
plain KDE interface with `./scripts-user/restore-kde.sh`. Full instructions,
including CMake installation and uninstall, are in
[Install and run](docs-public/getting-started/install.md).

## Requirements, RAM and GPU

- **Memory requirements:** **4 GiB minimum** (matching the 1-job build cap below `4.6 GiB` in `scripts-user/lib/setup-resources.sh` and budgeting up to `~400–450 MiB` peak PSS with popups open alongside Plasma Wayland); **8 GiB+ recommended** for multi-monitor setups, window previews, PipeWire spectrum and parallel native builds.
- **Observed runtime footprint** (measured via `/proc/<pid>/smaps_rollup` across `qs`, `punchi-window-state` and lock helper on Fedora Wayland): `~232 MiB` total PSS on cold start and `~282–296 MiB` (`0.29 GiB`) total PSS after ~11 hours of desktop use. Top-panel windows, policies and providers stay unloaded while **Show top panel** (`topBarEnabled`) is off, the KDE session adapter loads on demand only while the top panel is active or PunchiMenu is open, popups load on demand and release after closing, Desktops preview/wallpaper subscriptions activate only while the **Desktops** tab is open, and `RuntimeMemoryControl` defers a glibc `malloc_trim(0)` pass once PunchiMenu and all top-panel popups have closed or the top panel is disabled.
- **GPU vs CPU split:** Qt Quick renders via RHI (`OpenGL`/`Vulkan` over Wayland EGL, never software fallback), using hardware transforms (`Scale`/`Translate`/`opacity`) and single-pass `Kirigami.ShadowedRectangle` / `ShadowedTexture` shaders; QML wave math and KDE/Wayland providers (`D-Bus`, `KService`, `PipeWire`, `sysfs`, `punchi-window-state`) run on the CPU. NVIDIA GPU telemetry (`libnvidia-ml.so.1`) skips suspended `D3cold` discrete GPUs without waking them.

## Compatibility

Fedora 45 (CI headless graph plus daily Wayland session on KDE Plasma 6.8.4, KWin
6.8.4, Qt 6.11.2 and Quickshell 0.2.1) and Fedora 44 are the validated
environments. Arch Linux (rolling), CachyOS (including a 2026-12-05 user report
on KDE Plasma 6.8.3 and Quickshell 0.3.2 Wayland) and Debian 13.7 KDE have
partial build/start checks; prolonged use and full visual inspection remain
pending. Quickshell uses private Qt APIs, so its binary must match the Qt
version it was built for.

See [Compatibility](docs-public/getting-started/compatibility.md) for the
validated matrix, what each row exercised, and the dependency risks.

## Development

```bash
cmake --preset dev
cmake --build --preset dev
ctest --preset headless
```

`ctest --preset headless` runs the `unit` and `qml` labels without a graphical
session; GitHub Actions runs `scripts-dev/ci-headless.sh` on Fedora 45. The
complete graph adds the `session` label, which needs a live KDE Plasma/KWin
Wayland session. Read [AGENTS.md](AGENTS.md) for project rules,
[CONTRIBUTING.md](CONTRIBUTING.md) for the branch and evidence workflow, and
[Development](docs-public/development.md) for the full route.

## How it is built

`shell.qml` composes the enabled top-level modules; `modules/` owns each surface,
`components/` the shared primitives, `services/` the data and coordination, and
`adapters/kde/` the native KDE boundary. A view emits intent, a service decides,
an adapter talks to the desktop, and reactive state flows back.

```mermaid
flowchart TD
    Root["shell.qml"] --> Modules["modules/<br/>dock, topbar, menu, recent, folders, settings"]
    Modules --> Components["components/"]
    Modules --> Services["services/"]
    Services --> Adapters["adapters/kde/"]
    Adapters --> Native["Punchi.Kde and punchi-window-state"]
    Native --> Desktop["KDE Frameworks, KWin, Wayland"]
    Services -. "reactive state" .-> Modules
```

The complete map and the dependency direction are in
[Architecture](docs-public/architecture/overview.md).

English is the source language. Shipped Qt translation catalogs (`es`, `pt_BR`
and `de`) cover runtime QML, JavaScript and native C++ strings, and settings
update existing surfaces through reactive state.

## Author and development assistance

Punchi Dock Quickshell is developed by PunchiSoft. AI coding agents are used as
development support for implementation, review and documentation. The maintainer
remains responsible for all changes, validation and published content.

## Origins and attribution

The base of this project is [Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
the Plasma applet whose dock, item model, motion and interaction this port
rebuilds with desktop integration for KDE/KWin. Separately, KDE's native
[`plasma-workspace`](https://invent.kde.org/plasma/plasma-workspace) repository
was used as a design and capability reference specifically for the top-panel
system-tray / quick-controls module (and only for that module). See
[NOTICE.md](NOTICE.md) for reused code, assets and attribution.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).

The agent skills under [`.agents/skills/`](.agents/skills/README.md) may be reused
and adapted. Keep their `license` field, the copyright notice and any
`metadata.source` entry that names the project they came from, and citing this
repository with the commit you took them from is appreciated. The skill catalog
states the exact conditions.
