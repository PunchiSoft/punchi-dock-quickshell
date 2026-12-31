# Features

Reference for what the dock does today. Each page states the implemented
behavior and the validation that remains outstanding; a capability that is
planned but absent appears under **Not implemented yet** instead of being implied
by its absence.

Status vocabulary:

- **Implemented**: the code path exists and its component or headless checks pass.
- **In development**: the code path exists but a contract or surface is incomplete.
- **Pending validation**: implemented, with a real-session, visual or physical
  check still missing.
- **Planned**: scoped in the [roadmap](../roadmap.md), not implemented.

| Page | Covers | Status |
| --- | --- | --- |
| [Applications and windows](applications-and-windows.md) | Pinned launchers, launching, activation, window previews with Aurorae close button, context menus and running markers | Implemented; headless checks pass, broader physical KDE checks pending |
| [Containers](containers.md) | Folder containers, Home and Downloads, recent applications and item icons | Implemented; desktop/theme visual validation pending |
| [PunchiMenu](punchimenu.md) | The fullscreen application menu | Implemented |
| [Top panel](top-panel.md) | Control Centre, tray visibility, notifications, calendar, performance, virtual desktops and [PunchiSound](top-panel.md#clock-well--telemetry-balloon) | Implemented; physical USB, Bluetooth pairing and audio-device checks pending |
| [Media and updates](media-and-updates.md) | Media transport, Trash and the Discover update badge | Implemented; broader real-session media validation pending |
| [Appearance and motion](appearance-and-motion.md) | Magnification, bounce, tooltips, placement and keyboard navigation | Implemented; final visual review pending |
| [Desktop integration](desktop-integration.md) | Autostart, KWin minimize effects, [Punchi Radial](desktop-integration.md#punchi-radial-window-switcher) and coexistence with Plasma | Implemented; physical KWin checks pending |

Configuration is documented separately: the settings window, dock modes and
portable profiles live under [Configuration](../configuration/README.md).

## Not implemented yet

- Remaining top-panel controls beyond the documented set: application global
  menu and additional widgets (airplane mode, Wi-Fi hotspot and opt-in
  notification history are implemented).
- Drag and drop: reordering by dragging and pinning from the desktop or a menu.
  Dropping files onto an item is documented in
  [Applications and windows](applications-and-windows.md#dropping-files).
- PunchiMenu favourites, named folders, hiding applications and drag and drop inside
  the menu (a configurable global shortcut already exists).
- Quick notes, separators and further widget cards beyond the implemented
  Clock Balloon Media + PipeWire spectrum, Weather, Performance, Power Profile
  and Desktops cards.

The parent project's README is the comparison point for these groups
([Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered));
this tree documents a capability only after it exists and names the absence
instead of implying it.

## Validation status

Implementation and validation are separate claims. Fedora 45 (CI headless graph
plus maintainer Wayland session on KDE Plasma 6.8.4 and KWin 6.8.4) and Fedora
44 (KDE Plasma 6.7.5 and KWin 6.7.5) are the validated environments. Arch Linux,
CachyOS and Debian 13.7 KDE have passed partial build and initial-start checks.
Physical USB safe removal, external DDC/CI brightness, physical KWin
multi-monitor hot-plug, native cursor feedback, prolonged use outside Fedora and
full visual inspection remain pending; see
[Compatibility](../getting-started/compatibility.md) and
[Troubleshooting](../troubleshooting.md).
