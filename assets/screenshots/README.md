# Screenshots

Reference captures of Punchi Dock Quickshell running on the development machine.
They document the current interface, not a default theme or a compatibility claim
for another desktop.

The top-panel and live dock preview captures were extracted on **2026-12-15** on
Fedora 45 with `plasmashell 6.8.4`, `kwin 6.8.4`, Qt 6.11.2 and Quickshell 0.2.1
on Wayland. The settings, container and native context-menu captures were
recorded on **2026-11-11** on Fedora 44 with `plasmashell 6.8.2`, `kwin 6.8.2`,
Qt 6.11.2, KDE Frameworks 6.31.0 and Quickshell 0.2.1 on Wayland. The wallpaper,
cursor and desktop theme are the maintainer's; the dock and top panel follow the
active Plasma theme through the configured palette.

## Published captures

### Top panel and live dock preview (2026-12-15, Fedora 45 / Plasma 6.8.4)

| File | Shows |
| --- | --- |
| `top-panel-dashboard.png` | Clock Balloon **Dashboard** tab: OS info card, weather atmosphere and forecast, monthly calendar, System Status and power profile. Hostname and weather city are blurred. |
| `top-panel-performance.png` | Clock Balloon **Performance** tab: CPU, RAM, NVIDIA GPU and Disk gauges, load average and power profile selector. |
| `top-panel-desktops.png` | Clock Balloon **Desktops** tab: four horizontal virtual desktops with wallpaper thumbnails, open/minimized counts and window list. |
| `top-panel-control-centre.png` | Top-panel **Control Centre**: Wi-Fi and Bluetooth toggles, quick-action grid, Dark mode switch, Brightness and Volume sliders, and MPRIS media card. The Wi-Fi SSID is blurred. |
| `dock-window-preview.png` | Bottom dock showing a live in-dock window thumbnail preview with its close button. |

### Dock settings, containers and KDE context menus (2026-11-11, Fedora 44 / Plasma 6.8.2)

| File | Shows |
| --- | --- |
| `settings-general.png` | Dock size, magnification, position, visibility, updates and recent applications. The profile header is blurred. |
| `settings-items.png` | Dock item list with **Add Item**, ordering and removal. The profile header is blurred. |
| `settings-popups.png` | Popup appearance and behavior. The profile header is blurred. |
| `settings-menu.png` | Menu appearance and behavior, including **Application order** (Alphabetical) and the **Scroll bar** switch, off by default. The profile header is blurred. |
| `recent-applications-list.png` | Recent applications container in its first-run **List** presentation, cropped to the popup. |
| `recent-applications-grid.png` | The same container in **Grid** presentation, cropped to the popup. |
| `container-view-menu.png` | **View content as**: Grid, List and Detail, plus the extra **Fan** mode. |
| `fan-view.png` | Home container in the extra **Fan** mode; Grid, List and Detail are the standard presentations. The fan surface is translucent, so it keeps the blurred desktop behind it. |
| `context-system-settings.png` | Integrated native KDE menu example: the dock menu for System Settings, with its KDE actions. |
| `context-terminal.png` | Integrated native KDE menu example: the dock menu for Terminal, with new window and new tab actions. |

The opaque 2026-11-11 popups are cropped to their own contour with a transparent
background, so the desktop does not show through the menu edges. The fan view
and the 2026-12-15 top-panel and live preview captures keep a clean wallpaper
margin around their translucent surfaces and shadows. The System Settings and
Terminal captures only represent the integrated native KDE menu, like the menu
Dolphin opens on right-click; they are not separate dock features. Containers
use Grid, List and Detail normally; Fan is an extra mode available when the
popup edge can host the arc, and a side dock presents a stored fan as Grid.

## Privacy and capture notes

- `settings-*.png` blur the profile header before publication.
- `top-panel-dashboard.png` blurs the hostname and weather city before
  publication.
- `top-panel-control-centre.png` blurs the connected Wi-Fi SSID and crops
  outside the screen-recorder tray indicator.
- Downloads container captures from both sessions are not published because
  their labels show local file names; the grid presentation is represented by
  `recent-applications-grid.png` instead.

Keep published captures under 10 MB. Scale them in the README with the `width`
attribute instead of rewriting the file, and avoid cropping the window so
tightly that the title or the close control disappears.
