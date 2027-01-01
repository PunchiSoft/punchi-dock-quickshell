---
name: modification-cycle
description: Stage scoped implementation. Use when a new feature or multi-commit change starts.
license: GPL-3.0-or-later
---

# Feature stages

1. Read `docs-private/state.md`, then at most three named records when needed.
   Keep the user's request authoritative. If scope/acceptance is already explicit,
   do not load `requirements-capture` to restate it.
2. Apply `branch-baseline` before editing. Explicitly set aside unrelated work;
   start from updated main and name the branch in the eventual commit/PR.
3. For major UI work, start with the prototype stage in
   [qml-ui-creation](../qml-ui-creation/SKILL.md) as defined in AGENTS.md.
   Identify the smallest observable stage and implement it. Load a domain skill
   only at the stage that triggers it: new boundary → `architecture`; changed
   layout → `screen-geometry`; motion → `animations`; changed input path →
   `accessibility`; new runtime text → `localization`. Existing Qt code does not
   automatically require every Qt/KDE skill.
4. For a new/unfamiliar/version-sensitive API, inspect installed metadata/headers
   and official version-matched references via `qt-kde-reference`. Use
   `kde-integration` when choosing a desktop mechanism, not for unrelated prose.
5. Run scoped evidence after implementation through `testing`. Separate static,
   loading, visual and session claims. Do not open a full suite just to document
   a plan, or load another verification workflow for the same result.
6. Delivery follows the owner's authorization and `commit-push-versioning` /
   `pr-delivery`. Implementation alone is not permission to commit, merge or release.

Write a decision record only for a costly-to-reverse decision: state ownership,
schema migration, KWin recovery, native workaround or release. Use the ignored
`docs-private/decisions/template.md` (under 20 lines). Ordinary reversible changes
live in the commit/PR and `Unreleased`; never append frozen per-change records.
