# Applications and windows

The core dock loop: pin applications, start them through KDE, bring an existing
window forward, and reach the actions KDE exposes for that application.

## Pinned applications

- Discover and search installed applications through KDE, add or reorder
  launchers, and save preferences.
- Eight preset application launchers plus the Home and Downloads containers and
  Trash form the initial configuration. The preset list is a default, not a
  requirement: every item can be replaced.
- A pinned item keeps its saved order. Unpinning updates the dock settings without
  modifying Plasma launchers.
- An item editor can choose a theme icon for a pinned application or folder
  container and store it by name, falling back to the item's own icon.

## Launching

- Native application launching through KService and KIO, with Wayland activation
  integration.
- A normal click activates an existing KDE window or minimizes an eligible active
  window before considering a launch.
- Startup launch coordination prevents a second normal launch while the
  application is starting.
- Window cycling and known running unpinned applications are implemented; an
  unpinned application with an open window can appear as a running entry without
  changing the persisted pins.
- Middle-click **New Window** uses the native new-instance request when a window
  exists and KIO otherwise.

Activation remains limited to the validated environment; physical KDE
foreground/restoration checks are pending. See
[Compatibility](../getting-started/compatibility.md).

## Context menus

A launcher's context menu combines, where the application supports them:

- **KDE desktop actions**, with hidden, separator and empty-command actions
  excluded. KDE supplies localized names and command parsing.
- **Recent documents**: the five most recent resources for the selected
  application in the current KDE activity. A cleared entry disappears from the
  model instead of being guessed. Clearing history uses the same
  application/current-activity query.
- **Unpin** and local dock pin settings.
- **Window actions** such as Move to Desktop, Maximize and Fullscreen for the
  selected application's window.
- **KDE Places navigation** for eligible file-manager launchers: the first group
  is inline, later groups open as navigation entries, and places that need device
  setup stay disabled. Only local `file`, `trash`, recent-documents and activities
  places are offered; a remote or custom KIO scheme is not part of this contract.

The menu is a nonmodal control in the dock's own window, so outside presses
dismiss it and reach the clicked control in one interaction. Escape restores
focus. A pending open is cancelled when another launcher activates. Dismissal
and focus behavior are documented in
[Dock runtime](../architecture/dock-runtime.md#popups-and-context-menus).

## Running indicators

A themed dot marks pinned applications with open windows. The marker follows
window data only, never a launch completion or a clicked selection.

Running markers exist with isolated validation and remain in development;
physical KDE checks are pending. The snapshot also carries activities and current desktop IDs, so
the optional filter can follow the current desktop and activity while pinned items
stay visible.

## Window previews

Hovering a launcher whose application has exactly one open window starts a
500 ms dwell. If KWin returns a frame, the magnified icon itself grows into an
in-dock preview of that window and the neighbouring icons move aside to make
room. The frame is a bounded static capture through KWin's
`org.kde.KWin.ScreenShot2` interface; it is not a live stream.

- The preview starts from the icon's current magnified geometry. Moving the
  pointer into the frame keeps it open; leaving the icon and the frame starts a
  260 ms close grace. Re-entering cancels the close, and the opening/closing
  animation reverses from its current progress.
- **Settings → Dock → Window previews** selects *Expand width and height* (the
  default, like the recent prototype), *Expand width only*, or *Off* to disable
  in-dock window previews. The width-only alternative freezes the icon's
  magnified height and follows the captured aspect, so it grows only in width.
  On the bottom dock, **Show side arrows** toggles the carousel overlay arrows
  without affecting wheel, two-finger, indicator, or keyboard browsing.
  The choice applies without a restart and is saved with the profile; older
  profiles use the default.
- The frame is clamped to the usable screen area, including the bottom dock's
  edge margin. If the usable frame is below the theme minimum, the normal icon
  stays and no preview opens. A rejected carousel stays idle until the pointer
  leaves the icon or the preview geometry or window count changes.
- For a single window, clicking the frame performs the same action as clicking the icon: activate,
  minimize, or launch. When the window allows closing (`windowActions(desktopId).closable`),
  a top-right close button (`PunchiDecorationButton`, `role: "close"`) uses the
  user's Aurorae window-decoration artwork (or a high-contrast `window-close`
  fallback) and requests `windowActivation.requestWindowAction(..., "close", null)`
  without activating the launcher. Middle-click keeps **New Window**, and
  right-click closes the preview and opens the existing context menu. Hover
  never takes keyboard focus; keyboard users keep the normal launcher path.
- A minimized window shows a preview when KWin returns a static frame; an
  excluded/protected window, a missing frame, a capture timeout or a closed
  application leaves the normal icon. A late result is discarded when the icon
  changes or the preview closes.
- With multiple eligible windows, the carousel lets you browse captures with
  the wheel, two-finger gestures, dots, arrow buttons, or keyboard. Up to five
  windows have individual dots. Larger groups show the current position and
  total. The outline and rounded corners follow each image's proportions,
  including during a slide. Switching windows keeps the controls and
  neighbouring icons in place. A title can appear while a capture is
  unavailable.

Settings → Dock also sets **Edge distance** (`0–48 px` slider), the
gap between the dock and its screen edge. Like **Size** and **Magnification**,
it previews live while the settings window is open (and reverts on Close/Escape)
on the bottom, left and right edges.

Only the horizontal bottom dock is validated. The current profile contract
accepts Bottom, Left and Right; top-edge placement is not a selectable dock
position yet.

## Native tiling editor

Settings → Windows offers **Edit tiling layout**, which invokes KWin's own
`Edit Tiles` global action through KGlobalAccel. Keycaps next to the button show
the configured shortcut, **Meta + T** by default. The button works with or
without an assigned shortcut whenever KWin's action is available. It follows
KWin and KGlobalAccel availability without a restart.

Punchi only triggers the action. Inside KWin's editor you can split, move or
remove custom tiles and choose the direction and place of each one; KWin owns the
editor and persists every tile, layout and padding change the user makes there.
The button does not define tiles, write `kwinrc` or carry a recovery record.
Clicking it with nothing to edit leaves the layout untouched and still opens
KWin's editor.

To place a window in a tile, drag its title bar with the left mouse button, hold Shift while dragging, and release the mouse button over the desired tile.

## Dropping files

Drag files from a file manager or another application onto the dock:

- An **application** opens them when its desktop entry declares their file
  types. A file manager shows a file selected in its folder and opens a folder.
- **Trash** moves local files to the trash.
- A **folder container** moves the files when they come from the same
  filesystem and copies them otherwise. An existing name gets a new one, so
  nothing is overwritten. Ctrl and Shift do not change the operation: on
  Wayland the dock never receives keyboard focus during a drag.

Items that cannot take the files dim while the drag is over the dock. Holding a
file over a running application for a moment raises its window, and dragging a
file to the edge reveals a hidden dock. Failures show a brief centered notice
and are logged; the shell has no undo action.

## Not included

Task/window management beyond the documented actions (including the context
menu's **Close**, **Move** and **More** window actions) is not ported.
Drag-to-pin and a separate task manager remain future work; see [Features](README.md#not-implemented-yet). Window previews use
static captures (with a multi-window carousel when more than one window is open). Live window streaming remains unimplemented.
