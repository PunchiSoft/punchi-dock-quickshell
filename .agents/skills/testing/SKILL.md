---
name: testing
description: Choose scoped checks and verify teardown. Use when testing changed behavior or reproducing a bug.
license: GPL-3.0-or-later
---

# Scoped verification

Choose the cheapest check that observes the changed contract; do not load a
second verification skill merely to repeat this procedure.

1. Name the regression to catch and inspect its existing test. Prose-only changes
   run no build/lint/suite; a parsed file runs its owning check. Skill metadata and
   links use `project_foundation`; AGENTS release declarations use `project_version`.
2. Qt-only view: Qt Quick Test. Registered Quickshell/native types: runtime probe.
   KDE/KWin behavior: isolated real-session probe. Offscreen success proves neither
   visual correctness nor desktop compatibility.
3. Configure/build only for new build registration, native changes or missing
   artifacts. Run the scoped test after the last edit. Expand to the full graph
   only for an identified dependency; report the reason, command/filter and count.
4. A new/changed service-to-adapter call first runs `adapter_contract`. Check
   members without invoking real desktop side effects. Runtime probes reject
   unexpected WARN/Warning/ERROR/Error output; do not add an exception to hide one.
5. Tests own temporary XDG roots, D-Bus names, sockets, processes and windows. One
   teardown path handles success, failure, signal and timeout. Close gracefully,
   then terminate only owned processes with a bounded wait. Never touch a dock
   the user started. Verify before/after owned counts; repeat process/window tests
   twice to detect residue. Hidden windows are not cleanup.
6. Wait for observable state, not arbitrary sleep. Resolve a recreated delegate
   inside the wait. Set an explicit budget below the isolated runner deadline for
   cross-process/service waits. Preserve behavioral assertions; fix production
   code or test isolation rather than removing checks, raising baselines or retries.
7. Report executed evidence and the remaining risk. Record versions for native
   capability claims and keep supported-version fallbacks. Do not test real Wi-Fi
   disconnection, trash emptying, microphone capture or session replacement.

Commands and isolation details: read the relevant section of
`docs-public/development.md` only when needed. Common entry points are
`ctest --test-dir <build> --output-on-failure -R '^<test>$'` and
`scripts-dev/run-isolated.py --build-dir <build> -- <command>`.
Load `verification-before-completion` only for a separate readiness audit, not as
an automatic final phase of every test.
