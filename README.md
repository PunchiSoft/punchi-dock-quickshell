# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Punchi Dock Quickshell logo"></p>

<p align="center"><strong>An animated dock, app menu, and optional top panel for KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt_BR.md) · [Deutsch](README.de.md)

[Quick start](#quick-start) · [Features](#what-it-does) · [PunchiSound](#punchisound) · [Screenshots](#screenshots) · [Compatibility](#compatibility)

Punchi runs alongside **KDE Plasma 6 and KWin on Wayland**. Start with the
dock, then choose whether to add the top panel, audio controls or a radial
window switcher. Plasma keeps its panels and session services.

> [!WARNING]
> **In development.** There is no stable release yet. We recommend trying
> Punchi without installing it. A Plasma Wayland session is required.
> X11 and other desktops are outside the project's scope.
>
> [Validated environments](docs-public/getting-started/compatibility.md) · [Known limitations](docs-public/troubleshooting.md#known-limitations)

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="The Punchi Dock Quickshell dock magnifying icons around the pointer and showing live in-dock window previews with a close button"></p>

<p align="center"><em>The dock magnifying icons around the pointer and expanding
single-window launchers into live in-dock previews on Fedora 45 with KDE Plasma
6.8.4, KWin 6.8.4 and Quickshell 0.2.1 on Wayland. The launcher set is the
maintainer's, not the first-run default.</em></p>

## Quick start

You need Git to download the project and a Quickshell build that matches
your distribution's Qt version. Run these commands as your regular user.

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

1. Choose **[5] Check runtime and build dependencies**. If anything is
   missing, see the [installation guide](docs-public/getting-started/install.md).
2. Choose **[3] Try it without installing**. The assistant builds Punchi and
   opens a separate trial profile, leaving your saved preferences untouched.
3. If you decide to install, reopen the assistant and choose **[1] Install or update**.
   This installs Punchi for your account. Choose **[4] Start the dock** to launch it.

To update the source, choose **[6] Check for updates** before running **[1]**
again. **[7] Uninstall** lets you keep your preferences. See
[how to stop Punchi and restore KDE](docs-public/features/desktop-integration.md#restoring-the-kde-interface).

**Languages.** The interface detects your system language. Switch between
English, Latin American Spanish, Brazilian Portuguese and German in
**Settings → General**. The setup menu supports English and Spanish.
Detailed help and technical guides are in English.

## What it does

To open **Settings**, right-click the PunchiMenu icon on the dock and
choose **Configure PunchiDock**. Click **Apply** to save changes without
closing the window.

| I want to… | Where to start |
| --- | --- |
| Launch apps and manage windows | Pin and reorder launchers on the [dock](docs-public/features/applications-and-windows.md), see live previews and right-click for recent documents. Drop files on compatible apps to open them. |
| Browse folders from the dock | Add a folder in **Settings → Items**. Choose [Grid, List, Detail or Fan](docs-public/features/containers.md) and browse subfolders. You can also add recent applications. |
| Find an app | Open [PunchiMenu](docs-public/features/punchimenu.md) fullscreen, type to search and arrange apps by name, category or manual order. You can assign a global shortcut. |
| Fit the dock to my screens | In **Settings → Dock**, choose screens, bottom or side placement, size, magnification and visibility. You can also [reduce motion](docs-public/features/appearance-and-motion.md). |
| Switch windows with Alt+Tab | Enable [Punchi Radial](docs-public/features/desktop-integration.md#punchi-radial-window-switcher) in **Settings → Windows → Window switcher** and click **Apply**. KWin keeps the switcher when Punchi closes. Turn it off there to restore the previous style. |
| Check updates or control playback | The [dock](docs-public/features/media-and-updates.md) shows a Discover update count, includes Trash and offers playback controls for compatible players. |
| Save my setup | Export and import [profiles with a preview](docs-public/configuration/profiles.md). In **General**, you can start Punchi automatically with Plasma. |

### Top panel and Control Centre

The panel is off by default. In **Settings → Panel**, enable **Show top panel** and
click **Apply** to access these controls.

- **Clock.** Check the weather, calendar with holidays, system performance and power profiles. Switch virtual desktops from their previews.
- **Control Centre.** Manage Wi-Fi, hotspot, airplane mode, Bluetooth, brightness and volume. Pin quick actions and choose which controls appear on the panel.
- **Notifications.** Toggle **Do Not Disturb** from the panel. Plasma keeps notification history. If no notification server is running, you can enable Punchi’s fallback server.
- **Sound.** Open the volume indicator to [choose devices or adjust individual apps](docs-public/features/top-panel.md#sound-detail-and-volume-indicator).
- **Tray.** Choose which icons stay visible, which stay hidden and which appear when you [expand the accordion](docs-public/features/top-panel.md#third-party-tray-strip).

### PunchiSound

<p align="center"><img src="assets/demo/punchisound-presets.webp" width="688" alt="Scrolling through the five visible rows of the PunchiSound preset list in the Spanish interface"></p>

[Watch the preset demo · WebM · 7 s · no audio](assets/demo/punchisound-presets.webm)

Open **Clock → Media**. Choose a player, control playback and watch the live
audio spectrum. Choose the classic or side artwork layout in
**Settings → Panel → Clock & Dashboard**.

1. Enable **PunchiSound** to adjust the current audio output. Processing starts off. Switching players leaves the output unchanged.
2. Pick one of **14 presets** or adjust the **six bands** to create a custom curve.
3. For an additional effect, enable **Sound mode**. Choose **Auto, Music, Cinema, Games, Voice or Night** and adjust **Intensity**. Turn the mode off to keep the equalizer alone.

The equalizer requires PipeWire and is unavailable in virtual machines.
Processing pauses if Punchi detects a conflicting equalizer.

Punchi remembers settings per output. While the equalizer is active, mode
changes blend over 40 ms without reconnecting the PipeWire output.
**Smart anti-clipping** limits digital peaks in sound modes. The indicator
cannot measure the volume reaching your ears. Use **Settings → General → Notices and warnings** to turn audio popups on or off. They appear on first use of a sound mode and when volume crosses 100%.

[More about the panel, player and audio](docs-public/features/top-panel.md#clock-well--telemetry-balloon)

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

**First beta, not published.** The tree declares version
**0.2.0-beta.1** for the first public release. No tag or GitHub Release exists
yet. The [changelog](CHANGELOG.md) records the prepared release and keeps new
pending work under `Unreleased`.

[Attribution](NOTICE.md) · [License](LICENSE) · [Changelog](CHANGELOG.md) ·
[Security](SECURITY.md) · [Contributing](CONTRIBUTING.md) · [Support](SUPPORT.md)

## Requirements, RAM and GPU

- **System memory.** 4 GiB minimum. We recommend 8 GiB or more for multiple displays, live previews, the audio spectrum or parallel builds.
- **Observed usage.** In one Fedora Wayland session, Punchi and its helpers used about 232 MiB of proportional memory (PSS) at startup and 282–296 MiB after 11 hours. Usage varies with hardware and enabled features.
- **Graphics and audio.** Qt Quick uses the GPU to render and animate the interface. PunchiSound processes audio on the CPU.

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

> [!NOTE]
> **Made with love, for the community.** A native port of the [Punchi Dock
> Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) plasmoid,
> built to go past what a plasmoid can do in KDE Plasma. Some say docks went out
> of fashion, like the punchi punchi; only Windows forgot about them, and Linux
> never will.
>
> **Linux for everyone!**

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
