# Menu

The fullscreen application menu (PunchiMenu). It is an overlay layer surface per
screen: `PunchiMenuWindow` composes `PunchiMenuBackdrop`, `PunchiMenuHeader` and
`PunchiMenuSections`, and `PunchiMenuController` in `services/` decides which
screen owns the open surface. The header, the grid and the corner close control
share one chrome gutter from `config/PunchiMenuGeometry.js`, so the control keeps
the same distance from the top and the side edge and the gap follows the screen
size.

`PunchiMenuState` (in `services/`) owns the query, the order, the sections and
the selection, so the view stays a view and the whole listing is testable
without a compositor. The default order is alphabetical, one section without a
heading; the category order is one setting away, and
`services/PunchiMenuCategories.js` turns the desktop entry's categories into its
ordered sections. The adapter publishes the raw `categories` role, so a grouping
decision never depends on a KDE API in the view. The query matches the desktop entry's name, the item's own title and its
comment, and the lowercased text is prepared once per catalogue revision instead
of once per keystroke. `PunchiMenuTile` carries five hover modes (the fifth, Hop, follows the owner's jump reference) ported from
the original menu, and `PunchiMenuHighlight` is their single owner; the sections
view publishes `pointerEmphasis` down to the tiles, so the band is the pointer's
or the keyboard's and never both.

The header has two presentations selected by **Settings → Menu → Search button
and session controls**. `PunchiMenuHeader` keeps both: the reference one centres the
search entry under the distribution identity, and the compact one shows a
two-island stage — `PunchiMenuSearchField` grown from a circle into the pill plus
`PunchiMenuSessionIsland`, the four session intents. In the compact presentation
the same header owns the merged/split state, so `PunchiMenuWindow` only decides
whether Escape or a backdrop click collapses the islands before closing; the
search island animates `x` and `width` with one coupled `SpringAnimation`, the
session capsule follows it while it shrinks and its buttons scale down, and
reduced motion applies the final state at once. The session capsule reads capabilities and emits
one intent: the menu window forwards it to the shared `PunchiSessionActionService`,
so KDE keeps ownership of the action and its confirmation dialog.

The surface is created on the first open for a screen through a `LazyLoader`
and kept through the closing fade; it is released once the controller no longer
reports that screen as mapped. `PunchiMenuState.displayRows` prepares a heading row per named
section and rows of at most `columns` applications, and `PunchiMenuSections` is
one vertical `ListView` of those rows. The delegate count therefore follows the
viewport plus one row of cache, not the catalogue: a section with 500
applications is 72 row delegates in the model, and only the visible ones exist.
`displayRowFor()` maps the flat selection to its row, so the keyboard reveal is
one `positionViewAtIndex()` call. A wheel gesture settles on the nearest row
boundary so the resting view never shows half a cell; opening always starts at
the top and never reveals the previous selection.

Scrolling belongs to `Kirigami.WheelHandler` with the list as its target. That
handler applies the system's scroll lines and smooth-scroll preference, so a
high-resolution wheel and a touchpad keep their fine deltas instead of a local
notch constant. `PunchiMenuState` keeps the flat index of the current cell and
maps it to a section offset; `moveVertical()` keeps the column across sections
and `moveHorizontal()` continues in the neighbouring section.

A settings change to the application order rebuilds the sections; a search
collapses them to one flat list without headings, because the user asked for a
match rather than for the group it belongs to.

Settings are not embedded here. A Plasma applet had to host its own settings
view; this shell has a settings window, so the menu page lives in
`modules/settings/PunchiDockMenuSettings.qml` under its own category.

## Application actions

The secondary button on a tile, or the Menu key on the current cell, opens
`PunchiMenuAppContext` anchored to that cell inside the same fullscreen surface.
The surface is the shared theme balloon: its tail points up when the card opens
below the cell and down when the card flips above it, and it stays inside the
layer window because placement is a binding over the measured card.
The surface mirrors the native launcher's application menu with the entries KDE
reports for that desktop entry: the `.desktop` actions, Places, Recent Files
with **Forget Recent Files**, **Open New Window**, **Pin to Dock** or
**Unpin from Dock**, and **Edit Application…** through KMenuEdit. A query that
KDE cannot answer for the application hides only its own row.

`PunchiApplicationContextService` resolves the selected application, its
actions, recent documents, Places and pin state, so the menu does not repeat
the dock's context logic. The surface stays inside the layer window: Escape or
a click outside closes it and returns keyboard focus to the menu. A launching
action closes the whole menu; pinning keeps it open. Plasma containment entries
such as Add to Desktop or Add to Panel are not offered because this shell does
not own a Plasma containment.
