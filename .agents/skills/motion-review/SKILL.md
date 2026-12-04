---
name: motion-review
description: Audit motion without editing code. Use when asked to investigate inconsistent animation or frame cost.
license: GPL-3.0-or-later
metadata:
  source: Punchi Dock Remastered motion pack, adapted for Quickshell and KDE Plasma/KWin
---

# Audit motion

This is the read-only motion workflow. Do not change QML or automatically load
`animations`, other domains, or every reference.

1. Bound the requested surface and reproduce the symptom without disrupting KDE.
2. Find its animation owner, trigger, properties, curve source, duration source,
   reduced-motion criterion and host visibility lifecycle. Inspect the existing
   code, not just declarations of intent.
3. Check retargeting, repeated input, closing before hiding, layout work, delegate
   count and effects. Distinguish approved elastic references from accidental
   oscillation. Compare geometry and behavior with the owner's reference.
4. For findings only, consult the applicable category in the
   [finding catalogue](references/finding-catalog.md). It is optional classification
   detail, not another workflow to load in full.
5. Report only actionable findings: priority, file:line, observed symptom, cause,
   recommendation, risk and LOW/MEDIUM/HIGH cost. Mark a suspected defect as
   unconfirmed when reproduction or session evidence is absent.
6. Separate static observations, component tests, Quickshell loading, visual
   comparison and measured frame time. A count of `Easing.*` includes valid
   `BezierSpline` selectors and is not a count of profile violations.

Before proposing a fix, identify the acceptance check that failed and whether a
previous attempt exercised it. Repeated owner corrections are evidence of a
validation gap, not proof of one specific animation defect. Hand implementation
to `animations` only when the user requests changes.
