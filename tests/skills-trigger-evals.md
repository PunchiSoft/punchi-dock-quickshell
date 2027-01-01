# Skill trigger evals

A skill only helps when it activates. The `description` field carries the whole
triggering decision, so it is measured rather than assumed.

This is a manual procedure with a fixed query set. It is not wired into CTest:
activation depends on the agent client, its model, and the session, so a
deterministic assertion would be a false guarantee.

## Code editing scope

Check the behavior required by AGENTS.md independently of skill loading.
Use a fresh session for each case and record the observed behavior.

| Request | Expected behavior |
| --- | --- |
| Fix the volume label clipping in QML. | Inspect the relevant layout, fix and verify it without a new prototype. |
| Fix the C++ audio adapter after a port change. | Trace the audio route and verify the native change without a UI prototype. |
| Redesign the output selector for first-time users. | Use qml-ui-creation and review a standalone interactive preview before integration. |
| Explain why this shortcut is unavailable. | Explain the evidence without starting implementation. |

## Procedure

1. Start a fresh chat in the repository with the skill set enabled.
2. Send one query verbatim, without extra context.
3. Record whether the expected skill was loaded. In VS Code, the session log and
   the Agent Customizations editor show which skills were consulted.
4. Repeat each query three times; model behavior is not deterministic.
5. Compute the trigger rate per query.
6. A should-trigger query passes above 0.5; a should-not-trigger query passes
   below 0.5.
7. After editing a description, re-run only the queries that name that skill,
   plus every near-miss that shares its vocabulary.

## Query set

Should trigger:

| # | Query | Expected skill | Why it is not obvious |
|---|---|---|---|
| 1 | "revisá el diff antes de que lo commitee" | `code-review` | the user never says "review" or "skill"; the intent is a pre-commit check |
| 2 | "¿esto está listo? quiero abrir el PR" | `verification-before-completion` | asks about readiness, not about evidence levels |
| 3 | "antes de tocar nada, qué entra y qué no" | `requirements-capture` | scope question with no feature named |
| 4 | "agregué una skill y nunca se activa" | `skill-authoring` | describes the symptom, not the fix |
| 5 | "the dock stutters when I move the pointer fast" | `animations` | symptom, not the word "animation" |
| 6 | "el switch de auto-ocultar no hace nada" | `control-connection-review` | a broken control, no mention of tracing |
| 7 | "¿podemos usar la campana nativa de KWin?" | `kde-integration` | asks about a native mechanism without naming the framework |
| 8 | "este texto nuevo de aviso, ¿lo apruebo?" | `notice-copy-approval` | approval question, not a copy request |
| 9 | "borrá el popup viejo y sus restos" | `safe-removal-review` | imperative deletion with implicit consumer checks |
| 10 | "the popup row and the selected row look the same" | `selection-emphasis` | visual complaint, not a state-model term |
| 11 | "voy a empezar esto, armame la rama" | `branch-baseline` | asks for a branch, never mentions `main` or the base |
| 23 | "el menú se traba cuando tengo 500 aplicaciones" | `performance-budget` | a symptom report, not the word optimization or a delegate |
| 25 | "el menú recorta la última fila en 1440x900" | `screen-geometry` | names a symptom, not a geometry method |
| 26 | "¿cuántas columnas entran y qué espaciado de Kirigami uso?" | `screen-geometry` | asks for a count and units, not a named skill |
| 28 | "el ícono se convierte en el panel, no aparece de golpe" | `animations` | describes a symptom, never says morph or animation |
| 29 | "hacé que la fila se transforme en la tarjeta al abrirla" | `animations` | describes a transformation, not a technique |

| 31 | "que el hover tenga un rebote suave" | `animations` | hover bounce now belongs to the consolidated implementation owner |
| 33 | "Make a working mockup so I can compare both window switchers before we plan the change." | `qml-ui-creation` | interactive comparison before implementation |
| 34 | "Redesign the settings page so I can choose a window layout visually." | `qml-ui-creation` | major UI change without naming a prototype |

Should not trigger, near misses:

| # | Query | Must not trigger | Why it is a near miss |
|---|---|---|---|
| 12 | "explain how Qt Quick bindings work" | `code-review` | reviews vocabulary, general knowledge request |
| 13 | "add a comment to the PR on GitHub" | `verification-before-completion` | "PR" appears, but the task is a GitHub action |
| 14 | "rename `theme` to `palette` across the repo" | `requirements-capture` | mechanical refactor already scoped |
| 15 | "what does agentskills.io say about allowed-tools?" | `skill-authoring` | external documentation lookup |
| 16 | "why does Plasma restart my panel after login?" | `kde-integration` | Plasma topic, but a user-environment question |
| 17 | "increase the popup width by 20 px" | `selection-emphasis` | popup geometry, not selection emphasis |
| 18 | "translate the README to English" | `localization` | documentation language, not runtime catalogs |
| 19 | "delete build/ and rebuild" | `safe-removal-review` | generated output, no consumer graph |
| 20 | "summarize what changed in 0.1.45" | `code-review` | changelog reading, no diff review |
| 21 | "does this animation look good to you?" | `motion-review` | aesthetic opinion, no audit requested |
| 22 | "mergeá esta rama en main" | `branch-baseline` | `main` appears, but the task is a merge request |
| 24 | "¿por qué Qt Quick crea todos los ítems de un Repeater?" | `performance-budget` | general Qt knowledge, no change or budget to set |
| 27 | "renombrá `gridUnit` a `spacing` en todo el repo" | `screen-geometry` | mechanical refactor, no layout calculation |
| 30 | "¿cómo funciona un morph target en Qt Quick 3D?" | `animations` | 3D blend shapes, not a 2D surface transition |
| 32 | "revisa solo la ortografía del README" | `animations` | prose does not trigger motion implementation |
| 35 | "Explain what a QML prototype is." | `qml-ui-creation` | asks for a definition only |

## Recording

Report activation observations in the task or delivery evidence; do not create
a per-change record. Record the client, model, date, per-query score, and the description that
changed. A
trigger rate below threshold is evidence about the description, not about the
query.
