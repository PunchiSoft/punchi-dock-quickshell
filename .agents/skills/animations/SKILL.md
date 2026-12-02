---
name: animations
description: Decide what moves in Punchi Dock Quickshell, classify each transition, and keep dock magnification, popup hover, press feedback and closing surfaces coherent. Use when adding or judging a transition, a hover effect, or an opening and closing surface.
license: GPL-3.0-or-later
metadata:
  source: Punchi Dock Remastered motion pack, adapted for Quickshell and KDE Plasma/KWin
---

# Motion policy

Turn state changes and interactions into brief, legible, cheap motion. Do not add
motion for its own sake: every movement must improve feedback, comprehension,
spatial orientation, continuity, or perceived responsiveness.

## Flow

```mermaid
flowchart TD
    A["State change or interaction"] --> B["Name trigger, states and UX goal"]
    B --> C{"Motion class"}
    C -->|"necessary or useful"| D["Short microinteraction"]
    C -->|"decorative"| E["Do not add unless requested"]
    C -->|"harmful"| F["Remove or replace"]
    D --> G["Interruptible and reversible"]
    G --> H["Theme duration; reduced motion reaches the final state"]
    H --> I["Validate interruption, orientation and cost"]
```

## Coordination

- `fluid-motion` chooses the Qt Quick mechanism and keeps reversal continuous.
- `morph-transition` chooses the technique when the silhouette, not only the
  position, becomes another surface.
- `motion-review` audits existing motion without changing code.
- `animation-performance` checks per-frame cost and theme durations.
- `motion-design` coordinates a change that mixes input policy and motion.
- `surface-effects` decides material, blur, and shader levels.
- `accessibility` covers focus, keyboard, and reduced motion.
- `qml-ui-creation` and `quickshell-development` cover the component itself.

## Diagnose before proposing

Identify the element, trigger (hover, focus, press, selection, model update,
popup open/close, drag, loading, error), initial and final state, UX goal,
frequency of use, panel orientation and available size, expected cost, and the
reduced-motion alternative.

Classify the animation:

- `necessary`: communicates a transition that would otherwise be confusing.
- `useful`: improves feedback or continuity without being essential.
- `decorative`: adds no clarity; do not add it unless explicitly requested.
- `harmful`: delays, distracts, breaks accessibility, or costs without benefit.

## Rules

- The dock is a frequently used tool, not a permanent scene: prefer short
  microinteractions. Exits are slightly faster than entries.
- No default bounce, elasticity, or continuous loops.
- Do not scale text when it can lose sharpness or legibility.
- Do not animate properties that force relayout when a transform reads the same.
- Interruption is mandatory: fast hover, press, or model changes must never leave
  an inconsistent visual state. Final states always belong to the current target.
- Do not block an action until an animation finishes.
- Keep one source of truth per coordinated transition.

### Contextual expansion

When a launcher, button, or action opens a nearby menu or selector, treat control
and result as one interaction: the surface is revealed from the activation point
and affected neighbours yield space legibly; closing returns space and focus to
the origin. See [the shared doctrine](../references/motion-doctrine.md).

- Rest is visually calm; the first visible change answers input without delay.
- Shape, position, clipping, and appearance of one expansion move together and
  can be reversed from any point.
- A brief pressure deformation belongs to chosen controls, not every surface.
- The compact Punchi Menu search is the reference for contextual elastic
  openings. Reuse `Easing.OutElastic` with the shared
  `PunchiMotion.expansionElasticAmplitude` and `expansionElasticPeriod` tokens.
  Quick controls use 1.6 times the Kirigami long duration on one progress
  value for scale, rise, and opacity from the gear's actual position. Use
  the active popup for input and focus, reverse from the displayed value,
  and settle immediately with reduced motion.
- When the surface changes shape and not only bounds, `morph-transition` decides
  between a container transform, a path morph and a fusion; the expansion still
  keeps one progress and one curve.
- Do not lose focus, available action, or spatial relation when the panel
  resizes or reduced motion is active.

### Popup hover

Popup rows share [PunchiPopupRowHighlight](../../../components/PunchiPopupRowHighlight.qml).
It owns hover, selection, focus, press, the fill fade, and the single hover pulse.
Rows scale their content with `visualScale`; they never re-implement the profile.

- The pulse is a one-shot response to pointer entry: 3% rise in 95 ms and a
  125 ms return, matching Punchi Menu's reference hover. The rise uses
  `PunchiMotion.enter` and the return `PunchiMotion.move`. Leaving mid-pulse
  settles to 1.
- Press lives in the same surface (0.97, `veryShortDuration`), so an interrupted
  gesture still ends at rest.
- Hover and keyboard focus stay distinct: focus paints a ring, not another fill.
- Reduced motion reaches the same fill and press states without scaling.

## Durations

Prefer theme durations: `Kirigami.Units.veryShortDuration`, `shortDuration`,
`longDuration`, `veryLongDuration`. Scale them multiplicatively for a role; do
not clamp them with a fixed floor such as `Math.max(80, ...)`, which overrides
the user's animation-speed preference. Custom values need a documented reason
next to the code; the popup pulse keeps 95/125 ms for parity with Punchi Menu.

## Easing

- The shared curve tokens in [`config/PunchiMotion.js`](../../../config/PunchiMotion.js)
  are the default:
  - `enter` (`0.23, 1, 0.32, 1`) for appearing, arriving and responding to input.
  - `exit` (`0.215, 0.61, 0.355, 1`) for leaving on the shorter close duration.
  - `move` (`0.77, 0, 0.175, 1`) for on-screen movement between equivalent states.
  - `drawer` (`0.32, 0.72, 0, 1`) for a surface that slides in and out.
  - `ease` (`0.25, 0.1, 0.25, 1`) for hover fills and colour changes.
- Bind a token with `easing.type: Easing.BezierSpline` and
  `easing.bezierCurve: PunchiMotion.<token>`. Qt expects six numbers: control1,
  control2 and the fixed `1, 1` end point, not the four-value CSS notation.
- Both entering and leaving use an ease-out. Never use an ease-in on a short
  close: it starts nearly stationary and then snaps. The auto-hide uses `drawer`.
- `OutQuad`/`OutCubic` only where an existing reference profile specifies them,
  such as the two-hop bounce. Do not extend them to a new surface.
- `InQuad`/`InCubic` remain only in reference profiles that have not migrated
  yet (the dock wave's leave fade, the badge and the Trash confirmation). Do not
  add a new one.
- `OutBack`/`OutElastic`/`OutBounce`: only with functional justification and
  small amplitude.
- `Linear`: only for continuous values such as progress, drag, or pointer
  tracking, never for state transitions.
- Elements that move as a unit share one curve and one duration: menu content
  and backdrop, a popup and its tail, a container and its Fan arc.
- Read [the curve catalogue](references/curves.md) before adding or changing a
  curve.

## Reduced motion

- Use one criterion per component and document it. Prefer the component's
  `motionEnabled`/`settings.effectiveReducedMotion` over local duration checks.
- Remove wide travel and decorative pulses; keep essential feedback.
- Always reach the same final state, including focus and press.
- Do not rely on motion as the only state indicator.

## Performance

Check concurrent animations, animated delegates, relayout, binding loops,
permanent timers, blur, shadows, shaders, and offscreen layers. Measure before
adding effects; a low-cost transform repeated per delegate stops being low cost.
Never claim fluency from an offscreen test.

## Validation

1. `qmllint` for the changed files.
2. Slow and fast pointer travel over the element and its neighbours.
3. Interruption in both directions at mid-animation.
4. Final state after repeated interruptions.
5. Reduced motion: same functional state, no decorative scaling.
6. Horizontal and vertical panel, real size and scale.
7. For popups, delegates, or `shell.qml`, run the applicable runtime check.

Report what changed, why the motion adds clarity or feedback, what was executed,
and what still needs a real KDE session.
