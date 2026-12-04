---
name: animations
description: Implement coherent Qt Quick motion. Use when changing animation, hover, morphs, elasticity or visual effects.
license: GPL-3.0-or-later
metadata:
  source: Punchi Dock Remastered motion pack; Material container transform, LiquidMorph and Quickshell SDF concepts adapted for Qt Quick; see NOTICE.md
---

# Implement motion

Own the whole motion change here: policy, Qt mechanism, interruption and frame
cost. Do not load another skill just because it is mentioned. Load a specialist
only when its stated trigger occurs; references below are optional detail.

## Procedure

1. Name the element, trigger, start/end state, owner reference and observable
   defect. Distinguish useful feedback from decoration; add decoration only when
   requested. Record acceptance in the task, not another plan document.
2. Inspect the existing component and `config/PunchiMotion.js`. Use `enter` for
   appearance, `exit` for closing, `move` between states, `drawer` for sliding,
   `ease` for fills. Bind `Easing.BezierSpline` plus a shared curve token; never
   copy a bezier array or invent a curve in a delegate.
3. Choose one mechanism: `Behavior`/`Transition` for discrete state;
   `SmoothedAnimation` for a moving target; a render-thread Animator for a
   transform/opacity; a bounded direct function for cursor magnification. One
   progress coordinates a surface and its tail. Never animate with timers,
   per-frame JavaScript, polling or service/FFI calls.
4. Retarget from the displayed value. No stop/start inversion, fixed `from`,
   queued closing or input delayed until animation ends. Keep Wayland geometry
   static; animate inside it. Closing must finish before hiding the host.
5. Keep layout/text metrics stable. Prefer transform and opacity. One reduced-
   motion criterion settles every animated property and preserves focus/actions.
   Theme durations scale multiplicatively; no fixed floor. A zero duration
   settles explicitly. Explain a custom duration next to the code.
6. Assign cost: LOW for a few existing transforms/opacity; MEDIUM for multiple
   surfaces or path retessellation; HIGH for animated effects/large layers or
   layout. MEDIUM/HIGH needs a measured reason and a cheaper fallback.
7. Verify the changed interaction: repeated input, reversal at mid-flight,
   close/reopen, theme speed, reduced motion and actual supported size/orientation.
   Run scoped lint/component/runtime probes via `testing`; do not read a second
   review or testing skill for the same evidence. Report unobserved session/frame
   performance explicitly. A static scan cannot prove fluidity.

## Existing reference behavior

- `PunchiPopupRowHighlight` owns row hover/press: reuse it, do not clone the pulse.
- The compact Punchi Menu search is the owner-approved elastic opening reference.
  Preserve its shared expansion amplitude/period and one reversible progress;
  do not replace approved elasticity with a generic spring or generic no-bounce rule.
- Spring parameters are physical parameters, not bezier curves. Match the approved
  reference, test retargeting, and snap reduced motion. Do not call `stop()` on a
  Behavior-owned animation. Existing unshared easing types remain migration debt;
  do not silently claim the profile is enforced throughout the repository.
- Uniform decorative loops may intentionally use the default linear curve; explain
  the reason and stop them while hidden, paused or reduced. This is not a rule for
  state transitions.

## Read only for the named condition

| Condition | Reference |
|---|---|
| New curve family or disputed reference timing | [Curve catalogue](references/curves.md) |
| Continuous dock pointer geometry | [Magnification](references/dock-magnification.md) |
| Several delegates, layers or expensive concurrent effects | [Cost classification](references/cost-classification.md) |
| One control becomes another surface | [Morph patterns](references/morph-catalog.md) |
| Blur, shadow, glass or shader requested | [Effect levels](references/effect-levels.md) |
| Input bursts, competing hover or retargeting | [Interaction detail](references/interaction.md) |

Read only the relevant reference. `motion-review` is for a requested read-only
audit, not a prerequisite for writing an animation.
