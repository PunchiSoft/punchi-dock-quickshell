---
name: qml-ui-creation
description: Build QML views. Use when prototyping, adding controls or redesigning UI.
license: GPL-3.0-or-later
---

# QML UI creation

Inspect the owning module and installed Quickshell type metadata before writing a
surface. A view that cannot be loaded without the shell runtime cannot be tested.

## Interactive prototype

Use this stage for new surfaces, major layout or interaction redesigns and
requested mockups. Skip it for minor fixes or explicit direct implementation.
Respect requests limited to advice or planning.

1. Inspect the existing surface and nearby patterns. Identify the user task,
   the confusing interaction and the visible result to compare. Reuse an
   existing prototype when available.
2. Build a standalone Qt 6 window under ignored
   `docs-private/reference/<feature>-demo/`. Reuse safe project visuals,
   theme icons with fallbacks, spacing and motion. Use sample data and
   in-memory controls. Keep the demo independent of the live shell, KWin,
   global shortcuts, user settings and installation. Label simulated actions.
3. Make the main interaction usable with pointer and keyboard. Show alternatives
   side by side when comparison helps. For motion, offer a short replay and
   a reduced-motion state. Treat proposed notices as draft copy.
4. Launch the demo locally and inspect the first-use experience, focus,
   disabled, empty and error states where applicable. Check the primary action,
   narrow layouts, scaling and light/dark themes. Provide a screenshot or preview,
   a repeatable launch command and a short list of simulated or untested states.
   Report any display limitation. A mockup cannot establish compositor behavior.
5. Refine the demo with the owner. Use the approved design to define the final
   plan, including affected modules, interactions, fallbacks, accessibility,
   performance and acceptance tests. Carry forward prior approvals. When the
   request ends at the mockup, leave production files and installation untouched.
6. For authorized implementation, port reviewed pieces into their owning modules,
   follow the flow below and compare the result against the approved demo.
   Keep fixtures and launchers private. Follow notice-copy-approval for product
   notices and the normal installation and PR authorization rules.

## Implementation flow

```mermaid
flowchart TD
    A["New surface or control"] --> B["Name the owning module and shared primitive"]
    B --> C["Thin window wrapper plus import-clean view"]
    C --> D["Inputs as properties, outputs as intent signals"]
    D --> E["Native KDE presentation and theme roles"]
    E --> F["Separate selection, hover, focus, press and disabled"]
    F --> G["Add the view to tests/qml"]
    G --> H["Lint, component suite and runtime load"]
```

## Procedure

1. Name the module that owns the surface and the primitive it should reuse.
2. Split the window wrapper (Quickshell or `Window`, host, geometry) from the
   view (content, interaction), so the view loads in Qt Quick Test.
3. Declare inputs as properties, outputs as intent signals, and state as
   reactive reads; no commands, persistence, or desktop calls in delegates.
4. Use native KDE presentation before custom painting.
5. Separate selection, focus, hover, press, and disabled states.
6. Add the view to `tests/qml/` and run lint plus the component suite.

## Rules

Default to native KDE presentation: enable `RespectSystemStyle`, use the
`org.kde.desktop` style and native `Menu`, `MenuItem`, `ItemDelegate` and
Kirigami controls before adding custom painting. Take colors, focus, hover,
radii, shadows and fonts from `Kirigami.Theme`/`Kirigami.Units`; never encode a
plausible-looking KDE color. When Plasma 6.8 Union is active, verify it as an
installed capability rather than assuming its beta behavior.

Keep process commands, persistence, and desktop work out of delegates. Preserve
reactive settings, keyboard operation, and separate interaction states. In
selection lists, selection/highlight is the single primary emphasis; do not
render pointer hover on another row while a current item is selected. Hover and
focus may differ, but they must not stack into competing backgrounds.

A transient row in a popup, menu or arc has no durable selection, so one band is
shared: the owner publishes `pointerEmphasis`, real pointer motion takes it, a
Tab/Backtab/Shortcut focus reason releases it, and the row binds
`hovered && pointerEmphasis` and `visualFocus && !pointerEmphasis`. Forward the
opening focus reason from the caller instead of forcing `Qt.TabFocusReason`.

## Gotchas

- A view importing `Quickshell` or `Punchi.Kde` cannot be instantiated by Qt
  Quick Test; keep the wrapper thin and the view import-clean.
- `pragma ComponentBehavior: Bound` is already used across the dock and settings
  views; a delegate that reaches a free id without it breaks when the component
  is instantiated from a model.
- A hard-coded pixel size ignores `Kirigami.Units` scaling and breaks the dock on
  a scaled output.
- Two surfaces that both animate the same state fight each other; one owns the
  transition.
- A delegate cannot decide which input moved last; only the surface that receives
  both the pointer and the focus can own `pointerEmphasis`.
- `Window.window` and `Window.activeFocusItem` are attached properties: read them
  on an `Item` (`root.Window.window`). A `Window` object inside `Connections`
  warns and never updates.
- `onCompleted` that writes a property the view also binds hides a missing
  default rather than fixing it.
- Do not assume Plasma-injected globals, and do not map desktop-wide behavior to
  Hyprland.

## Validation

```bash
ctest --test-dir build --output-on-failure \
  -R '^(qml_lint|emphasis_contract|dock_components|folder_container)$'
python3 scripts-dev/validate-qml.py "$(command -v qmllint6 || command -v qmllint)"
```

Report lint, component test, runtime load, and visual inspection separately.
