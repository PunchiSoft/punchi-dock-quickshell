# Tests

Source of every CTest entry this project registers. `CMakeLists.txt` adds each file
with a label, and CI runs only the labels a compositor-free Fedora host can satisfy.

## Labels

96 entries: 18 `qml`, 73 `unit`, 5 `session`.

| Label | Needs | Entries | Selected by |
| --- | --- | --- | --- |
| `unit` | nothing beyond the built artifacts | 73 registered unit entries; see `PUNCHI_UNIT_TESTS` in `CMakeLists.txt` | `ctest --preset headless`, CI |
| `qml` | `qmltestrunner` or `qs`, offscreen | `qml_lint`, 3 QML runner entries and 14 Quickshell probes over `runtime/` fixtures, including `dock_context_legibility` | `ctest --preset headless`, CI |
| `session` | a live Plasma/KWin Wayland session | `settings_reload`, `topbar_runtime`, `brightness_runtime`, `energy_runtime`, `dnd_runtime` | a developer, never CI |

`session` results belong to a real desktop. A passing `unit` or `qml` run is not visual
or KWin validation: the 14 offscreen Quickshell probes verify lifecycle, models and
reactive state, not what the compositor paints.

## Layout

| Path | Holds | Naming |
| --- | --- | --- |
| `*_test.cpp` | QtTest cases for models, catalogs, KWin state and search | `<domain>_test.cpp` |
| `*_test.py` | drivers that run a binary, a QML runner or a solution flow | `<domain>_test.py` |
| `*_runtime_test.py` | probes that load Quickshell or a session service; most run offscreen with an isolated XDG root, and the four `session` entries also need a live compositor | `<domain>_runtime_test.py` |
| `qml/` | Qt Quick Test cases for dock interaction and model reactivity | `tst_<domain>.qml` |
| `folder-container/` | QML input owned by `folder_container_test.py`, copied into a temporary tree | `tst_<domain>.qml` |
| `runtime/` | Quickshell `shell.qml` fixtures and their QML cases | `shell.qml`, `tst_<domain>.qml` |
| `fixtures/` | owned data files a test copies | descriptive name |
| `qmllint-upstream.json` | the accepted upstream lint diagnostics, compared by `qml_lint` | one file |
| `architecture-allowlist.json` | the written reason for each layer exception | one entry per exception |

The `_runtime_` infix marks a Quickshell runtime probe, not a compositor
requirement and not a size: the 14 offscreen probes run with an isolated XDG root
and no `--session`, while the four entries under the `session` label add
`run-isolated.py --session` and need the live Wayland socket. `settings_reload`
keeps the name its file and the changelog use, without the infix. Every other
Python test passes with no compositor.

`skills-trigger-evals.md` is documentation, not a test: it holds the query set used to
check that a skill description activates on the right requests, and
`.agents/skills/README.md` links it. CTest does not execute it.

## Contracts

Several entries gate repository rules, delivery layout or test health rather
than one component's behavior. They must keep failing when their rule is broken:

- `project_foundation`: skill license fields, the skill catalog, the reuse notice,
  the `docs-public/` section indexes and the rule that a published page never
  links into `docs-private/`.
- `architecture_contract`: layer direction, module cycles and root-level state in
  `shell.qml`, using `architecture-allowlist.json`.
- `component_naming`: the `Punchi` prefix, reserved Qt names and the empty
  `naming-baseline.json`.
- `localization_contract`: XML validity, placeholder/tag parity, line-shift
  invariance and 100% source→catalog parity across QML, JavaScript and C++.
- `settings_persistence_contract`: every editable settings key in `snapshot()`
  is observed by `PunchiSettingsStore` and `PunchiSettingsEditService`.
- `project_version` / `changelog_contract`: tracked version declarations and the
  Unreleased format against the newest changelog heading.
- `emphasis_contract` / `motion_contract` / `test_timing_contract` / `flaky_quarantine`:
  one selection band, motion invariants, delegate-wait budgets and the empty
  quarantine list.
- `build_dir_ownership` / `build_selection` / `shell_removal`: a build tree is
  removed only when this checkout owns it, the intended build is selected, and a
  removal keeps the installed contract.
- `user_setup_scripts` / `user_setup_install` / `cmake_install`: setup help,
  removal and install layouts, and the installed entry points.

## Rules

- Every test owns its temporary XDG data, caches, processes and sockets, and cleans
  them after success, failure, signal and timeout. No test instance stays running.
- A test never reads or changes the user's real configuration, and never closes a dock
  the developer started by hand.
- Captures are explicit: `--capture` retains developer previews locally, and a
  normal run leaves no artifact.
- Existing behavioral tests are protected. Diagnose production code first; removing,
  disabling or weakening a test needs explicit authorization.
- Keep one file per behavior area and the name of the behavior, not of the widget.

## Running

```bash
cmake --preset dev          # generic tree at build/dev
cmake --build --preset dev
ctest --preset headless     # labels unit and qml

ctest --test-dir build/dev -L 'unit|qml|session'   # the session route
```

`docs-public/development.md` owns the commands, the build routes and the limits of
each level of evidence.
