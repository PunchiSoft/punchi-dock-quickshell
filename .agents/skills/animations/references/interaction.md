# Interaction and motion

Adapted from the Punchi Dock Remastered motion pack, GPL-3.0-or-later.

Use only when input bursts, retargeting or competing hover cause the defect.

- Separate transient hover, press, keyboard focus and durable selection. One
  surface owns emphasis; hover never steals focus.
- A popup controller owns open/close intent, animation progress and input lifetime.
  A delegate emits intent and never persists settings or calls KDE.
- Repeated input retargets the displayed value. Preserve velocity when appropriate;
  do not recreate animations, pin the initial value or queue a later close.
- Keep the origin recognizable while opening, resizing and reversing. The active
  popup receives input once content is usable; closing returns focus to its caller.
- Keep affected neighbors in the same coordinate space and use one progress for
  related properties. Do not animate text size or relayout the whole subtree.
- For an approved spring reference, tune against the reference at normal and slow
  speed; test interruptions rather than declaring a damping number correct.
- Test pointer enter/leave, press/drag/cancel, keyboard navigation and model changes
  during opening and closing. Reduced motion reaches the same usable final state.
