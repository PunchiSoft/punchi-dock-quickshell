# Skill catalog

Skills are independent entry points, not a dependency graph. Read AGENTS.md once;
load a skill only when the current task matches its trigger. A cross-reference is
not an instruction to recursively load another skill or all its references.

## Routing

- A motion change uses `animations`; a read-only motion audit uses `motion-review`.
- Existing-surface animation edits do not automatically need architecture, layout,
  accessibility, localization or API research. Load them only for a changed boundary,
  geometry, input path, runtime string or unfamiliar symbol, respectively.
- A named verification task uses `testing`. A separate readiness audit may use
  `verification-before-completion`; do not run both procedures for the same evidence.
- Read one specialist reference for its stated condition. If a second is necessary,
  identify the unresolved decision first. Reuse text already read in this task.

## Catalog

| Skill | Trigger |
|---|---|
| [accessibility](accessibility/SKILL.md) | Check focus, keyboard and accessible names. Use when interactive controls or accessibility behavior change. |
| [animations](animations/SKILL.md) | Implement coherent Qt Quick motion. Use when changing animation, hover, morphs, elasticity or visual effects. |
| [architecture](architecture/SKILL.md) | Check module ownership and dependencies. Use when adding a service, adapter or shared component. |
| [branch-baseline](branch-baseline/SKILL.md) | Verify an updated main base. Use when creating or switching a work branch. |
| [code-review](code-review/SKILL.md) | Review an exact diff for defects. Use when asked to review changes or prepare delivery. |
| [commit-push-versioning](commit-push-versioning/SKILL.md) | Prepare an approved commit or push. Use when the user requests Git publication or a release. |
| [control-connection-review](control-connection-review/SKILL.md) | Trace intent to observable KDE state. Use when a control or setting has no effect. |
| [documentation](documentation/SKILL.md) | Maintain published English docs and honest claims. Use when documentation or attribution changes. |
| [kde-integration](kde-integration/SKILL.md) | Choose supported native KDE mechanisms. Use when integrating KWin, Plasma or KDE Frameworks. |
| [localization](localization/SKILL.md) | Check translated runtime strings and catalogs. Use when UI text or supported languages change. |
| [modification-cycle](modification-cycle/SKILL.md) | Stage scoped implementation. Use when a new feature or multi-commit change starts. |
| [motion-review](motion-review/SKILL.md) | Audit motion without editing code. Use when asked to investigate inconsistent animation or frame cost. |
| [notice-copy-approval](notice-copy-approval/SKILL.md) | Approve explanatory wording before implementation. Use when adding runtime notices, tooltips or help. |
| [performance-budget](performance-budget/SKILL.md) | Bound model and delegate work. Use when collections grow, views lag or a data source changes. |
| [pr-delivery](pr-delivery/SKILL.md) | Deliver an approved pull request. Use when asked to open, update or check a PR. |
| [preflight-security-review](preflight-security-review/SKILL.md) | Review input, side effects and secrets. Use when launching processes, writing state or publishing. |
| [publication-review](publication-review/SKILL.md) | Audit public exposure and history. Use when changing visibility or creating a public mirror. |
| [qml-ui-creation](qml-ui-creation/SKILL.md) | Build modular Qt-only views and thin hosts. Use when adding QML surfaces or interactive controls. |
| [qt-kde-reference](qt-kde-reference/SKILL.md) | Verify installed Qt/KDE APIs and versions. Use when a symbol is unfamiliar or version-sensitive. |
| [quickshell-development](quickshell-development/SKILL.md) | Check Quickshell APIs and reload behavior. Use when changing shell types or diagnosing editor/runtime gaps. |
| [requirements-capture](requirements-capture/SKILL.md) | Define scope and acceptance. Use when the request leaves behavior or important constraints unclear. |
| [review-cycle](review-cycle/SKILL.md) | Diagnose reported regressions. Use when previous behavior fails or an earlier fix did not hold. |
| [safe-removal-review](safe-removal-review/SKILL.md) | Inventory and back up deletion targets. Use when deleting, moving or overwriting user or source material. |
| [screen-geometry](screen-geometry/SKILL.md) | Calculate available logical space and scaling. Use when a layout clips or grid geometry must change. |
| [selection-emphasis](selection-emphasis/SKILL.md) | Separate selection, focus and hover. Use when a current list, tab or grid item competes with pointer emphasis. |
| [skill-authoring](skill-authoring/SKILL.md) | Optimize skill triggers and context budgets. Use when adding, auditing or revising agent instructions. |
| [testing](testing/SKILL.md) | Choose scoped checks and verify teardown. Use when testing changed behavior or reproducing a bug. |
| [verification-before-completion](verification-before-completion/SKILL.md) | Audit evidence and remaining risks. Use when separately asked whether work is ready for delivery. |

## Optional motion detail

The `animations/references/` directory holds curves, magnification, morphs,
material levels, frame cost and input coordination. Its routing table names when
each is needed. `motion-review/references/` contains finding categories. None is
preloaded by the catalog. The former five motion skills were folded into these
references; historical file links were repaired without rewriting their decisions.

## Reuse and attribution

These skills are published with the project under `GPL-3.0-or-later`; the full
text is in [LICENSE](../../LICENSE). They began as original work for this project,
and the ones that adapt material from another project say so in their
`metadata.source`. You may copy, adapt and redistribute them, including inside
another agent, provided you keep:

- the `license` field of each `SKILL.md` frontmatter,
- the copyright and license notices of this repository,
- every `metadata.source` entry, which records the project an adapted skill came
  from.

The license already requires those notices, so nothing here adds a condition to
it. Citing this repository and the commit you took the skills from is appreciated
but is a courtesy, not a requirement. If you redistribute a modified catalog,
point the attribution at this repository instead of presenting the work as
original. `project_foundation` checks that this section and the `license` fields
stay in place.

## Conventions

- Descriptions include `Use when` and stay below 140 characters (target: 120).
- The foundation check enforces measured budgets and valid links. It does not prove
  model activation, instruction compliance or visual correctness.
- Use [trigger evals](../../tests/skills-trigger-evals.md) for fresh-session activation.
- Measure text with `python3 scripts-dev/audit-agent-context.py --check` from the
  repository root. Character/4 values are estimates, never actual billed tokens.
