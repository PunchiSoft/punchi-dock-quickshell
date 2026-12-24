# Containers

Containers group applications, folders or recent history behind one dock item.
They share the Grid, List, Detail and Fan presentations, the themed balloon
surface and the keyboard behavior.

## Folder containers

<p align="center"><img src="../../assets/demo/container-views.webp" width="720" alt="The Home container changing presentation: Detail, then Grid, then Fan, chosen from the Folder view menu"></p>

<p align="center"><em>The same Home container in <strong>Detail</strong>,
<strong>Grid</strong> and <strong>Fan</strong>, switching through the
<strong>Folder view</strong> menu. The clip is one continuous take from the
maintainer's session; <strong>List</strong> is not shown for a folder container.</em></p>

- Any local folder can become a container. Built-in **Home** and **Downloads**
  items are defaults, not special cases in the model.
- **Presentation**: Grid, List, Detail and Fan. A side dock presents a stored Fan
  as Grid because the arc needs a top or bottom edge. The Fan opens by
  stretching out of the dock icon: every row travels along the arc at one
  pace, icons grow as they go and names appear once the rows are apart.
  Closing takes the rows back into the icon. The recent-applications Fan
  stretches from its nearest row instead.
- **Settings → Popups → Fan** shapes every fan, recent applications included:
  **Maximum items** (3 to 12; a short screen shows fewer), **Curve angle**
  (−3° to 3° per item): negative leans left, positive leans right with the names
  on the opposite side, and 0° is a straight column; and **Animation speed**
  (50 % to 200 %) for opening and closing, on top of KDE's global speed.
- While a container is open its dock icon shows an open folder, and it closes
  once the popup is gone. Icons outside the folder family stay as chosen.
- Per-container sorting, subfolder browsing and a hidden-entry list.
- Drag an entry with the mouse to Dolphin, the desktop, another application or
  another dock item. The popup closes as the drag starts.
- **Folder view** and **Sort by** open submenus with a **Back to menu** row. The
  view and sort choices carry the same icons as PunchiDock Remastered: grid, list,
  detailed list, fan, name, size, date and type.
- The built-in **Home** container opens as Fan and lists only the standard
  KDE/XDG user folders through their localized names. Its first-run profile leaves
  subfolder browsing off, so a selected folder opens in the file manager.
- Every presentation ends with an **Open** row and marks browsable folders with a
  chevron. A right-click on an entry offers **Open in File Manager** and
  **Copy Path**.
- Columns come from the space the popup really has, so scrolling appears only when
  the entries do not fit, with a slim indicator that fades while the listing rests.
- A listing publishes at most 5,000 entries; a larger folder or an accidental
  mount point is truncated instead of filling the popup and its icon requests.
- Initial folder listing and subfolder navigation display the shared centered
  `PunchiBusyIndicator` until `FolderContents::ready` completes (with a
  contrast backplate in Fan mode, static fallback under reduced motion, and
  stale-entry activation blocked while navigating), while live incremental
  directory updates keep existing entries visible without flashing the busy
  indicator.
- Opening inside the balloon uses native KDE file opening and the preferred MIME
  application for the selected entry.

### Keeping folders in memory

In **Settings → Dock items**, select a folder and choose **Keep in memory**.
Punchi Dock can keep the names and metadata of the folder's direct children
ready for the next opening. File contents are not copied.

| Mode | When the background listing starts |
| --- | --- |
| **Never (lowest RAM)** (default) | The folder loads on demand. Choose this for the lowest idle memory use. |
| **After first opening (balanced)** | Once you open this shortcut in the current session. |
| **From startup (more RAM)** | A few seconds after startup, or sooner if you open the folder. |

The dock checks pinned folders in order, one at a time. Up to four root
folders share a budget of **5,000 entries**, including hidden files. Hidden
files stay hidden in the popup. Two shortcuts to the same location can share
a listing, but opening one does not count as opening the other.

Folders over budget, network mounts recognized by KDE and standard removable
media mounts under `/media` or `/run/media` load on demand. Subfolders also
load on demand. The budget limits the entries kept for faster reopening.
Actual memory usage varies with metadata, KIO caches and the displayed view.

When a listing is ready, the popup can reuse its rows while KDE checks for
changes. Removing a folder releases its slot. If an update fails, Punchi Dock
tries a fresh listing so the popup can report an inaccessible folder.

The listing is a native `KDirModel` provider with a sort proxy. Navigation history
and file-opening intents belong to `PunchiFolderNavigationController`; the
presentation components receive rows and emit intents. See
[Data and settings](../architecture/data-and-settings.md#containers).

## Recent applications

- Optional recent applications from KDE activity history, with a configurable
  count.
- **Presentation** chooses either extra dock launchers or one container item with
  a fixed glyph. The container is the first-run presentation.
- **Container view** offers Grid, List, Detail and Fan for the container
  presentation, in its own submenu with a **Back to menu** row. The first-run view
  is List.
- Pinned applications and applications with open windows are excluded in both
  presentations.
- Dock settings include a switch that writes KDE's remember-applications
  preference and a shortcut to KDE's Recent Files options. When KDE saves no
  application history, a short note explains how to enable it.
- History is read from KDE; the project does not maintain a second recent list.
  The query follows KDE's current activity, and falls back to all activities when
  the service reports none.

## Item and presentation settings

- Item editors choose a theme icon for any pinned application or folder container
  and store it by name.
- Containers carry their selected Grid/List/Detail view in the saved profile.
- Trash is offered only when not already pinned, and a removed container pin keeps
  its built-in Home or Downloads descriptor available.
- Popup size, height and icon size have their own **Popups** category. The grid,
  the list/detail rows and the fan keep independent glyph sizes.

Removing a user folder pin removes the descriptor, never the directory or its
contents. Applying or accepting the settings window publishes pending changes;
closing it discards them. See [Settings](../configuration/settings.md).
