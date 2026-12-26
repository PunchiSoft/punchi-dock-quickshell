---
name: localization
description: Check translated runtime strings and catalogs. Use when UI text or supported languages change.
license: GPL-3.0-or-later
---

# Quickshell localization

Before adding or revising a runtime string, verify it against the repository's
Qt translation mechanism (`TranslationController`, `punchi_translations`,
`translations/punchi_{es,pt_BR,de}.ts`). Quickshell is not a Plasma applet:
plain QML cannot assume the injected `i18n` functions exist.

## Flow

```mermaid
flowchart TD
    A["Runtime string"] --> B{"User-visible copy?"}
    B -->|"no"| C["Keep it internal"]
    B -->|"yes"| D["qsTr or qsTranslate with a stable context"]
    D --> E{"Placeholder or plural needed?"}
    E -->|"yes"| F["One complete string with named placeholders"]
    E -->|"no"| G["Check the longer-translation layout"]
    F --> G
    G --> H{"Catalog exists?"}
    H -->|"no"| I["English fallback only; no language claim"]
    H -->|"yes"| J["Rebuild, review and verify loading"]
```

## Procedure

1. Find the string in its surface and confirm it is user-visible runtime copy.
2. Wrap it with `qsTr` and a stable context, or `qsTranslate` when the context
   must be explicit.
3. Use named placeholders and plural forms instead of concatenating fragments.
4. Check that the surface still lays out with longer translations.
5. If a catalog exists, rebuild it and review every supported language.
6. Verify that the Quickshell configuration loads the catalog before claiming
   language support.

## Rules

- Use English source, stable context, placeholders, and plural support.
- Keep translations in catalogs and preserve reactive language updates where
  supported. Do not translate domain state prematurely.
- Include accessibility, tooltips, errors, and empty states in extraction.
- Run the tools of the chosen mechanism and review all supported catalogs.
- Verify loading and packaging in the Quickshell configuration; do not reuse
  KPackage locale paths or absent translation scripts.

Get explanatory-copy approval first when applicable. Never claim language
support with incomplete catalogs or confuse English engineering docs with UI text.

## Gotchas

- Shipped catalogs live in `translations/punchi_es.ts` (Latin American
  Spanish), `translations/punchi_pt_BR.ts` (Brazilian Portuguese) and
  `translations/punchi_de.ts` (German). `localization_contract` verifies XML
  validity, placeholders, line-shift invariance and 100% source→catalog parity
  via `lupdate` across QML, JavaScript and native C++.
- `i18n()` and `i18nc()` belong to the Plasma applet runtime. They are undefined
  in Quickshell and fail when the file loads, not when the string is shown.
- A view created behind a `Loader` keeps the language it was created with
  unless the binding is refreshed. Changing language is not a reload.
- Concatenating a translated fragment with a unit or separator cannot be
  reordered by a translator. Use one complete string with a placeholder.
- Translating `Accessible.name` separately from the visible label makes the two
  disagree for screen readers.

## Validation

```bash
rg -n 'qsTr|qsTranslate|i18n\(' --glob '*.qml' -g '!build/**'
ctest --test-dir build/dev --output-on-failure -R 'localization_contract|translation_controller|qml_lint'
```

State the mechanism, the catalogs reviewed, and whether loading was verified in
a running Quickshell instance.
