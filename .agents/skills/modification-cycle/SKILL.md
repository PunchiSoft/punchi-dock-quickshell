---
name: modification-cycle
description: Implement a feature in small reviewable stages on a branch from updated main, and record only the decisions that are costly to reverse. Use when starting a new feature or a multi-commit change.
license: GPL-3.0-or-later
---

# Feature stages

Read `docs-private/state.md` first, then at most three records it names; ask the
owner before opening a fourth or listing a whole record directory. Preserve the
user's request as the source of scope; inferred implementation details must not
expand the feature.

Write a decision record only when the change settles something costly to reverse:
user-state ownership, a schema migration, a KWin ownership rule, a native API
workaround, or a release. Use the ignored `docs-private/decisions/NNNN-<slug>.md`
with `docs-private/decisions/template.md` — Status, Context, Decision,
Consequences, under 20 lines. Every other change is recorded by its commit message
and its `## Unreleased` changelog entry; do not restate scope, file lists, the plan
or the diff. Stage boundaries live in `docs-public/roadmap.md`.

Start from `requirements-capture` when the scope or the acceptance criteria are
not already explicit in the request.

Proceed with already authorized work; ask only for missing decisions that affect
the result. Apply domain skills when their implementation stage begins.
Validate after editing, without running a full suite merely to write a decision
record.
When the change adds or edits a service → adapter call, run the `testing`
skill's synthetic adapter contract probe before other checks. Close only the
completed scope and distinguish implementation from pending runtime or user
validation. No legacy plasmoid gate is implied by this workflow.

## Flow

```mermaid
flowchart TD
    A["Request"] --> B{"Scope and criteria explicit?"}
    B -->|"no"| C["requirements-capture"]
    B -->|"yes"| D["Decide whether the change warrants a decision record"]
    C --> D
    D --> E["Reference gate before editing"]
    E --> F["branch-baseline"]
    F --> G["Implement in stages with domain skills"]
    G --> H["Validate after editing"]
    H --> I{"Owner confirms the change?"}
    I -->|"no"| G
    I -->|"yes"| J["commit-push-versioning, then pr-delivery"]
```

## Reference gate

Establish the API evidence before editing, not after. Apply `qt-kde-reference`
for the exact symbol, version availability and source, and `kde-integration` for
the native mechanism that should own the behavior.

The authoritative sources, in order, are the local reference notes, the installed
headers and QML type metadata, and the official documentation for the installed
release. An upstream checkout such as `kde-sdk/` is optional local evidence: it is
not bundled here and never replaces the installed metadata.

Record the symbol, version, source and evidence limits before implementing, and
prefer an existing Quickshell or KDE provider over a new service or adapter. When
the evidence is missing or version-sensitive, say so instead of assuming that
upstream behavior applies to this session.

## Delivery branch

Never make the first change on `main`. Apply `branch-baseline` before creating the
branch: it verifies local `main` against `origin/main`, proves the new branch
starts from `main`, and requires a stated reason for the exceptional sub-branch.
The name is `feat/<descriptor>`, or `fix/<descriptor>`, `docs/<descriptor>` or
`chore/<descriptor>` when the change is a correction, documentation-only or
repository-only. Do not reuse a branch that was already merged, and name the branch
in the decision record or the commit body.

"Commit and push" approves the implemented work on that branch and, per
`commit-push-versioning` and `pr-delivery`, publishes it with its delivery pull
request. It is not authorization to merge into `main`, create a tag or release,
or delete the branch; each of those needs its own request.
