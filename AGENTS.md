# Project instructions: Punchi Dock Quickshell

## Scope and product

This file is canonical for this repository. Scoped instructions may supplement it.
Skills in `.agents/skills/` carry the procedure; this file states what must stay
true. User instructions take precedence.

Punchi Dock Quickshell is a modular QML desktop interface hosted by Quickshell for
KDE Plasma 6/KWin on Wayland. Its native Qt/KDE module owns integration;
Rust is optional. Product scope and current capabilities live in README.md.

## Safe coexistence — current operating contract

Keep Plasma running. Do not remove panels, claim tray/polkit ownership, install
autostart, or replace the session. `scripts-user/start.sh` runs this project's
configuration in the foreground.

By default Punchi Dock Quickshell does not claim `org.freedesktop.Notifications`.
As a narrowly scoped opt-in exception, when the user explicitly enables
`notificationFallbackEnabled` (default `false`) while the top panel is active
and `org.freedesktop.Notifications` remains absent past its settling deadline, a
single coordinator in `Punchi.Kde` may attempt one non-queued registration per
absence episode (`DontQueueService | AllowReplacement`, never replacing an
existing owner), fail closed on lock/unknown lock state, persist no history to
disk, and release ownership immediately on loss, opt-out, panel disable, or
shutdown.

The global KWin minimize effect changes only after an explicit user selection and
only within `exclusiveGroup=minimize`. Before the first write, capture the presence
and boolean value of every discovered `Plugins/<effect>Enabled` key in the user-owned
`$XDG_STATE_HOME/punchi-dock-quickshell/owned-settings.json` recovery record
(fallback: `$HOME/.local/state/punchi-dock-quickshell/owned-settings.json`), reading the legacy
`punchi-shell/` record only when the new one is absent and preserving the original
snapshot during migration. Write it atomically with owner-only permissions before
touching `kwinrc`, keep that snapshot while the shell runs (a later selection
updates the values it wrote but never replaces it), write only keys whose effective
values differ from the requested state, and preserve unrelated KWin settings.

On clean shutdown and in `scripts-user/restore-kde.sh`, restore each owned key only
if its current presence and value still match the last state written: restore the
original value when it was present, delete the key when it was originally absent,
and treat a mismatch as an external user change that keeps the current value and
drops its ownership entry. Keep the record when restoration or its durable write
fails so the script can retry after an unclean exit, and run that recovery even when
the shell is already stopped. Closing the shell reveals the KDE interface with
Punchi-owned KWin settings restored; other Plasma configuration remains untouched.

## Modularization — primary requirement

- `shell.qml` only composes enabled top-level modules.
- `modules/<feature>/` owns a surface and its feature-specific interaction.
- `components/` owns visual primitives shared by confirmed consumers.
- `services/` owns data and coordination; no dependency on visual components.
- `adapters/kde/` is the boundary for KDE APIs when an integration needs them.
- `config/` owns settings and shared design metrics.
- `scripts-user/` contains reversible user entry points.
- `scripts-dev/` contains development tooling only, never runtime dependencies.

Preferred flow: view intent → service → adapter → desktop, with reactive state
flowing back to the view. No commands, persistence, or desktop calls in visual
delegates; wrap a Quickshell provider only for a concrete responsibility, never to
reproduce the diagram. No circular dependencies, catch-all managers, or business
logic in `shell.qml`.

`tests/architecture_test.py` (`architecture_contract`) fails the build when a layer
imports upwards or `shell.qml` holds root-level state or logic; an exception needs a
written reason in `tests/architecture-allowlist.json`, and a stale entry fails too.
Review cohesion at roughly 300–400 lines and extract responsibilities, not line
quotas. A stub module directory is not an implemented capability; keep QML
interfaces explicit and small.

## Component naming

File names define QML types. Prefixes express ownership; each layer directory is flat.

- Every QML type under `components/`, `config/`, `services/`, `modules/` and
  `adapters/` starts with `Punchi`.
- When more than one surface owns the concept, a second level names the surface:
  `PunchiDock*` for the dock and its items, `PunchiMenu*` for the application menu.
- A primitive shared by several surfaces keeps the product prefix and names its
  form: `PunchiBalloonSurface`, `PunchiFanView`, `PunchiEntryButton`.
- `menu` means the application menu. Context menus and popups are
  `PunchiDockContext*` and `PunchiPopup*`.
- Never create a local type named after a Qt or KDE type it would shadow, such as
  `Menu`, `MenuItem`, `MenuBar`, `MenuSeparator` or `MenuBarItem`.
- The native QML module stays `Punchi.Kde`; a type name never repeats it.

`tests/naming_test.py` (`component_naming`) enforces the prefix and the reserved
names, and `tests/naming-baseline.json` is empty and stays empty: fix a failure by
renaming the type, never by recording it, and a new type carries the prefix before
it lands. Renaming a type is its own mechanical change, never a side effect.

## UI and state

Use Qt Quick Controls, theme palettes, and verified Kirigami components. One shared
visual primitive per role owns its interaction profile: keep hover, focus, press,
selection, and drop intent distinct, never let hover steal keyboard focus, and avoid
duplicate mirrors of Qt/KDE rows. Settings update existing surfaces through bindings
without a restart, and asynchronous data uses reactive Qt models once a real
provider exists.

Use `animations` for motion/material changes and `motion-review` for read-only
audits. Load accessibility, selection and layout skills only when their own
triggers occur: no animation engine built from timers or per-frame service/FFI
calls, magnification bounded and continuous in one coordinate space, and a closing
fade finished before the surface hides.

## Language and copy

English is the source language for code, identifiers, comments, logs, tests,
scripts, skills, README and public docs. Runtime strings use `qsTr`/`qsTranslate`
with English fallback only; catalogs, extraction and packaging belong to
`localization`, and Quickshell has no Plasma-injected `i18n` globals.

Explanatory runtime notices need approved wording, location, trigger, emphasis and
length before implementation (`notice-copy-approval`); labels and internal records
do not. The requested overview and start/restore documentation are within the
authorized setup scope.

## KDE integration and compatibility

Native KDE integration is a product requirement: Quickshell hosts QML surfaces,
while desktop behavior uses supported KDE Frameworks/KWin integrations and respects
KDE preferences, with native adapters when a provider does not preserve the
contract (`kde-integration`, `qt-kde-reference`). Launching uses KService, KIO and
Wayland activation through the native module. Never simulate KDE cursor feedback in
QML; it stays subject to real-session validation. Rust remains optional.

Target Linux/KDE/Wayland: inspect installed headers, metadata and official APIs
before an integration, and treat a successful panel window as no proof of task
management, workspace control, or global shortcut support. Record the versions
actually tested, pair Quickshell with the Qt it was built for, never inherit
plasmoid, ABI or lint claims, and never silently raise the agreed minimum or claim
support from one machine. X11 is out of scope; other compositors stay unvalidated.

## Work and security

Read instructions, inspect files and Git state, and preserve unrelated work.
`modification-cycle` owns a feature and `review-cycle` a reported bug; both branch
from updated `main` through `branch-baseline` (`feat/`, `fix/`, `docs/`, `chore/`),
never on `main`. Keep one active work branch: finish, merge, or explicitly set aside
unmerged work before starting an unrelated change. A sub-branch is the exception and
needs a stated reason. Merging, tags, releases and pull requests need their own
explicit request.

`commit-push-versioning` owns a requested commit or push and the confirmation that
the change matches the request; `pr-delivery` owns the pull request and leaves merge
and cleanup to the user. Scope and evidence live in the commit and the pull request;
load only the domain skill triggered by the current stage; cross-references do
not recursively activate skills. Reuse instructions already read. Do not start
with a full suite.

Treat paths, desktop entries, URLs, JSON and external metadata as untrusted:
argument-based process APIs, explicit errors, bounded work, cancellation. No
telemetry or unrelated privilege/network/system changes. Native FFI isolates unsafe
code, defines ownership and threads, and prevents unwinding across it.
`preflight-security-review` runs when a change reads external data, launches a
process, writes user state, or precedes publication.

`safe-removal-review` covers material deletion, unrecoverable overwrite, and batch
moves: exact targets, consumers and collisions, a backup of ignored or untracked
material, and a verified inventory. Git cannot be assumed to recover local notes;
preserve license and copyright on reused code. Existing behavioral tests are
protected against removal, disabling, or weakening without explicit authorization:
diagnose production code first, add regressions that observe contracts, and never
raise baselines or hide new diagnostics.

## Validation and records

The workflow lives in `docs-public/development.md`: `cmake --preset dev` and
`ctest --preset headless` are the compositor-free route, every CTest entry carries
the `unit`, `qml` or `session` label, and CI runs `scripts-dev/ci-headless.sh` on
Fedora 45 selecting `unit|qml`. Lint metadata, component behavior, real Quickshell
loading, visual inspection and desktop compatibility are separate levels of
evidence: never present offscreen success as visual or KWin validation (`testing`,
`verification-before-completion`).

Classify the change before validating it. A prose-only change — a README,
`CHANGELOG.md`, `docs-public/`, `docs-private/`, skill text, a comment — runs no
build, lint or test: no test observes prose, so a result proves nothing. Run the
single check whose input you touched, for example `project_foundation` after a skill
frontmatter or `component_naming` after `tests/naming-baseline.json`. A file a test
parses still counts as code, and `AGENTS.md` feeds `project_version`. Code, build
registration or test inputs follow the normal route, and documentation shipped with
code follows the code.

Tests own the temporary XDG data, caches, processes and sockets they create and
clean up on every exit path, including signal and timeout, leaving no test instance
running; isolation and verified teardown belong to `testing`, and an instance the
user started stays untouched.

Published living docs live in `docs-public/` as indexed sections, `README.md` is the
landing page, and a behavior change updates the page that owns it. `docs-private/`
is the unpublished record root (`reference/`, `stages/`, `records/`, `decisions/`);
a published page never links into it, and `project_foundation` checks the indexes
and that rule. SDK trees, build output, credentials and local diagnostics stay
ignored, and no private evidence goes in tracked files (`documentation`).

A change is not a document. Write a decision record only when the change settles
something costly to reverse: user-state ownership, a schema migration, a KWin
ownership rule, a native API workaround, or a release. Shape in `modification-cycle`;
every other change is recorded by its commit message and its `## Unreleased`
changelog entry. Records are history, never the current state.

Reading is bounded: start from `docs-private/state.md`, then open at most three
records it names. Never list a record directory in full; search with `grep -l` or
`ls -t | head -5`. Needing more than that, or a whole record directory, is a stop:
ask the owner before reading on.

GitHub-ready files do not authorize a remote, commit, push, tag or release, and
testing never restarts or terminates Plasma.

## Release versioning

Versions identify releases, not commits: pending work accumulates under
`## Unreleased`, and the declared version changes only when the user requests a
release. Preparation follows `commit-push-versioning` — a dated heading, the next
Semantic Versioning number, and `PUNCHI_VERSION_BASE`, `PUNCHI_DISPLAY_VERSION`,
`CMakeLists.txt`, the About page, both READMEs, `AGENTS.md` and
`docs-public/versioning.md` synchronized — and `project_version` fails on
disagreement; before `1.0.0` a MINOR release may break compatibility and a
PATCH release may not. Documentation, tests, CI, skills and metadata alone never
justify a release. The declared version is `0.2.0-beta.1`, prepared for the first
public release, with no tag, release, or published version; `scripts-dev/check-version.py`
verifies the declarations. Keep configuration schema and QML module API versions
separate from the application version.
