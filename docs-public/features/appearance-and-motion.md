# Appearance and motion

The dock's visual behavior: magnification, launch feedback, placement and the
input that follows them. Theme colors, fonts and icon sizes come from the active
Plasma/Kirigami theme.

## Magnification

- Continuous hover magnification with a themed expanding background and tooltips.
- The magnification wave, tooltips, context menus, arrow-key navigation, running
  indicators and the native auto-hide edge follow the selected screen edge.
  Side popups open inward and icons stay upright.
- The wave is a bounded continuous function of pointer distance: three neighbours
  on each side receive graded magnification, and the full amplitude follows the
  selected zoom without a separately capped shoulder.
- Pointer coordinates and cell centers stay stable during the wave, so the icon
  under the pointer does not drift.
- The 100–300% zoom preference selects the interval from the theme-derived base
  size (100%, no enlargement) to three times that base. Larger base sizes are never
  shrunk.
- Tooltips remain unscaled and follow the rendered icon top or the inward-facing
  side. Running markers stay below the icon in every orientation.

The geometry and cosine formulas are described in
[Dock runtime](../architecture/dock-runtime.md#magnification).

## Shared motion curves

- The fullscreen menu, the popup family (context menus, folder and recent
  containers, Fan) and the auto-hide slide use one curve set defined in
  `config/PunchiMotion.js`.
- Opening and arriving motion uses a strong ease-out: most of the travel happens
  early and the surface settles into place. Leaving uses a moderate ease-out on
  the shorter close duration, so the surface does not linger. Hover fills and
  colour changes use a gentle ease. On-screen movement, such as the menu's row
  snap, uses a symmetric curve.
- The fullscreen menu and its backdrop share one open duration and one close
  duration, so they leave as a unit.
- Durations remain the Kirigami theme durations. Reduced motion still applies the
  final state without animation.
- The dock's auto-hide and dodge-windows entry slides in with a small `OutBack`
  settle (`1.35` overshoot), an edge-anchored scale (`0.93` to `1.0`) and a
  smooth opacity fade; the close stays brisk on the drawer curve, the input
  mask stays at the resting bounds, and reduced motion removes the settle,
  scale and fade.
- The dock wave, the two-hop launch bounce and the minimize reaction keep their
  own reference profiles.

### Standard elastic opening

The compact Punchi Menu search sets the project's standard for elastic
expansions from an on-screen control. The quick-controls card uses the same Qt
`OutElastic` curve with amplitude `0.85` and period `0.45`, shared through
`config/PunchiMotion.js`. The popup scales and rises from the gear's centre with
a fade, using one progress value and a duration of 1.6 times the Kirigami long
duration. The search keeps its own expansion duration.

Use the actual control position as the origin, allow a click to reverse the
motion from its current value, and give the active popup its input and focus
while the previous one fades. The exit is shorter than the entry. Reduced
motion applies the final state immediately. The
[top panel](top-panel.md) shows this profile in use.

## Text shadow

- The fullscreen menu, folder and recent containers, Fan rows and their labels
  keep the 0.25 theme-aware text shadow.
- **Settings → Menu → Right-click menu text shadow** controls only the dock's
  right-click menu. It is off by default so the 10 pt system font keeps a single
  sharp edge; turn it on for the doubled 0.25 theme-aware edge. A profile that
  already saved a choice keeps it.
- The Fan rows keep their shadow independently of that switch.

## Launch feedback

- A two-hop bounce preserves the original peaks and easing.
- Repeated clicks coalesce their feedback without suppressing activation intents.
- The bounce offset adds to the wave lift, while the frame, hit target and balloon
  remain tied to the control transform.
- The window reserves room for the maximum bounce amplitude.
- Disabled motion, hidden surfaces or disabled controls reset feedback immediately.

## Window minimize reaction

- Off by default. **Settings → General → Minimize reaction** offers **None**,
  **Slow bounce** and **Lateral ripple**.
- The dock observes each window that minimizes and reacts on the icon of its
  application, not on a guessed neighbour.
- **Slow bounce** moves only the target icon; **Lateral ripple** also moves up to
  two neighbours, later ones with less amplitude.
- A vertical dock bounces sideways; a horizontal dock bounces vertically. A ripple
  travels along the dock's main axis.
- The reaction uses transforms and theme durations, coalesces repeated minimizes,
  and settles at rest. Reduced motion disables it entirely.
- The count comes from KDE's window model, so grouping and multiple windows keep
  one icon.

## Minimize to the icon

- The dock publishes the resting rectangle of every launcher to KWin, so the
  compositor's minimize effect animates a window to the icon of its application.
- The path is the window helper's `org_kde_plasma_window_management` integration.
  A missing helper or protocol leaves the compositor's default animation and never
  blocks the click.
- This is independent of the **Minimize reaction** switch: the window travels to
  the icon even when the icon itself stays still.
- KWin chooses the closest published task geometry, so a Plasma panel or another
  dock that publishes the same window can receive the animation instead.
- Only the resting dock is published; a hidden dock does not claim a target.

## Reduced motion

- The dock reads Kirigami durations and detects disabled system animations.
- Settings expose a separate explicit reduced-motion override.
- Reduced motion removes displacement and animated entry, retaining at most an
  instant 8% active-item emphasis.

Closing surfaces finish their fade before hiding; a test may use a bounded
observation timer, but no timer drives an animation.

## Placement and screens

- Bottom, left or right placement.
- One dock on every connected screen, sharing one profile.
- **Screens and desktops** limits the dock to selected screens, virtual desktops or
  KDE activities.
- A selected screen is remembered across hot-plug, and the system primary screen
  is used while none is connected.
- An auto-hiding dock stays visible when its edge borders another monitor.
- Running markers can follow the current desktop and activity.

## Appearance settings

- Dock settings for icon size, magnification, edge distance, bounce, reduced
  motion, position and visibility. **Size**, **Magnification**, and
  **Edge distance** preview on the dock while the settings window is open; the
  pending values are not saved until Apply/Accept, and Close/Escape restores
  the saved appearance. Hover the dock to check the pending zoom.
- Popup settings for size, height, icon size and fan shape in their own **Popups** category,
  applied to the folder containers.

The categories, defaults and Apply/Accept/Close behavior are documented in
[Settings](../configuration/settings.md). Visibility modes and their effect on
screen reservation are in [Dock modes](../configuration/dock-modes.md).

## Keyboard and focus

- Keyboard navigation for the dock, its context menus, the settings window and the
  fullscreen menu.
- Hover never takes keyboard focus; the dock accepts on-demand focus and restores
  it when a popup closes.
- The fullscreen menu takes the keyboard only while it is open.

Automated checks do not establish screen-reader support, fractional scaling,
physical hot-plug or full visual quality. Those remain explicit validation gaps;
see [Troubleshooting](../troubleshooting.md).
