---
name: branch-baseline
description: Verify an updated main base. Use when creating or switching a work branch.
license: GPL-3.0-or-later
---

# Verify a branch base

1. Inspect status, current branch and worktrees; preserve foreign edits. Explicitly
   set aside unrelated unmerged work before switching. Use an existing suitable
   checkout; request a new worktree only when isolation is necessary.
2. Fetch `origin` and run `git rev-list --left-right --count main...origin/main`.
   The LEFT count is local-only (ahead); RIGHT is remote-only (behind). Both
   nonzero means divergence. Never force-reset either side.
3. Fast-forward local main with `git merge --ff-only origin/main` in its checkout.
   Create the dedicated `feat/`, `fix/`, `docs/` or `chore/` branch from that main,
   never a squash-merged feature. Do not move another worktree's checked-out branch.
4. Prove `git rev-list --left-right --count main...HEAD` is `0 0` and
   `git log origin/main..HEAD` is empty before editing. Report branch and base.
5. A stacked branch needs an explicit dependency or separate-review reason. Name
   its parent and inherited commits; do not stack by habit.

These checks need no runtime test or change note. Record scope in the eventual
commit/PR; never create a frozen per-change record. This skill owns Git baseline
checks only and does not activate `modification-cycle` recursively.
