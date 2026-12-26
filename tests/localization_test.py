#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Validate Qt translation catalogs and guard against line-shift/semantic bugs.

Checks (adapted from the Punchi Dock Remastered plasmoid validator for Qt TS):
1. Self-tests the contamination, placeholder, and non-English-source detectors
   on in-memory fixtures before scanning the repository.
2. No Plasma i18n*() calls exist in runtime QML (Quickshell uses qsTr/qsTranslate).
3. Every translations/punchi_*.ts is valid UTF-8 XML with matching language code.
4. Zero duplicate (context, source, comment) entries.
5. Zero empty, unfinished, vanished, or obsolete translations.
6. Zero translations accidentally prefixed with their own source/context string.
7. Zero stray/missing placeholders (%1..%9, %n) with exact multiplicity (Counter)
   and basic HTML tag parity.
8. Zero non-English UI words accidentally placed in <source> text.
9. Identical (context, source, comment, numerus) key set across all catalogs.
10. Clean lrelease compilation with -nounfinished.
11. Shifting every <location line="..."> number produces the exact same .qm binary,
    confirming Qt lookup uses (context, source) and cannot desynchronize on edits.
"""

from collections import Counter
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
RUNTIME_DIRS = ('components', 'config', 'modules', 'services')
FILENAME_RE = re.compile(r'^punchi_([a-z]{2,3}(?:_[A-Z]{2})?)\.ts$')
PLASMA_I18N_RE = re.compile(r'\bi18n(?:c|p|cp)?\s*\(')
PLACEHOLDER_RE = re.compile(r'%([1-9n])')
TAG_RE = re.compile(r'</?[a-zA-Z0-9]+>')
# Non-English UI words that must never appear as runtime source text.
NON_ENGLISH_SOURCE_RE = re.compile(
    r'\b(Aplicación|Configuración|Configurações|Einstellungen|Papelera|Lixeira|Papierkorb|'
    r'Vaciar|Esvaziar|Añadir|Adicionar|Hinzufügen|Eliminar|Excluir|Entfernen|Español|Deutsch)\b'
)


def find_lrelease() -> str:
    for name in ('lrelease-qt6', 'lrelease', 'lrelease6'):
        found = shutil.which(name)
        if found:
            return found
    for hint in ('/usr/lib64/qt6/bin', '/usr/lib/qt6/bin'):
        for name in ('lrelease-qt6', 'lrelease', 'lrelease6'):
            candidate = Path(hint) / name
            if candidate.is_file():
                return str(candidate)
    raise AssertionError('lrelease tool not found (expected lrelease-qt6, lrelease, or lrelease6)')


def find_lupdate() -> str:
    for name in ('lupdate-qt6', 'lupdate', 'lupdate6'):
        found = shutil.which(name)
        if found:
            return found
    for hint in ('/usr/lib64/qt6/bin', '/usr/lib/qt6/bin'):
        for name in ('lupdate-qt6', 'lupdate', 'lupdate6'):
            candidate = Path(hint) / name
            if candidate.is_file():
                return str(candidate)
    raise AssertionError('lupdate tool not found (expected lupdate-qt6, lupdate, or lupdate6)')


def extract_source_keys(lupdate: str) -> set[tuple[str, str, str, bool]]:
    files = [ROOT / 'shell.qml']
    for directory in ('components', 'config', 'modules', 'services', 'adapters/kde'):
        for pattern in ('*.qml', '*.js', '*.cpp', '*.h'):
            files.extend(sorted((ROOT / directory).rglob(pattern)))
    with tempfile.TemporaryDirectory(prefix='punchi-lupdate-') as tmp:
        ts_path = Path(tmp) / 'extracted.ts'
        result = subprocess.run(
            [lupdate, '-silent', *map(str, files), '-ts', str(ts_path)],
            capture_output=True, text=True
        )
        assert result.returncode == 0, f'lupdate failed: {result.stderr}'
        tree = ET.parse(ts_path).getroot()
    keys: set[tuple[str, str, str, bool]] = set()
    for ctx in tree.findall('context'):
        ctx_name = ctx.findtext('name') or ''
        for msg in ctx.findall('message'):
            src = msg.findtext('source') or ''
            cmt = msg.findtext('comment') or ''
            is_numerus = msg.get('numerus') == 'yes'
            keys.add((ctx_name, src, cmt, is_numerus))
    assert keys, 'lupdate extracted no source translation keys'
    return keys


def check_no_plasma_i18n() -> None:
    files = [ROOT / 'shell.qml']
    for directory in RUNTIME_DIRS:
        files.extend(sorted((ROOT / directory).rglob('*.qml')))
    offenders = []
    for path in files:
        for lineno, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
            stripped = line.lstrip()
            if stripped.startswith('//'):
                continue
            if PLASMA_I18N_RE.search(line):
                offenders.append(f'{path.relative_to(ROOT)}:{lineno}: {line.strip()}')
    if offenders:
        raise AssertionError('Plasma i18n*() call(s) found in runtime QML:\n' + '\n'.join(offenders))


def placeholder_counts(text: str) -> Counter[str]:
    return Counter(PLACEHOLDER_RE.findall(text))


def html_tags(text: str) -> list[str]:
    return TAG_RE.findall(text)


def find_contamination_prefix(translation: str, context: str, source: str) -> str | None:
    """Return a source/context prefix accidentally prepended to a translation.

    Always flags `<context><source>...`, `<source><source>...`, and multi-word
    sources prepended directly to a translation. For a single-word source, only
    flags concatenation when the next character starts a new capitalized word
    (e.g. `StateEstado` or `StopStoppen`), avoiding false positives on valid
    cognates such as German `List` -> `Liste` or `Detail` -> `Details`.
    """
    if not source:
        return None
    if context:
        ctx_prefix = context + source
        if translation.startswith(ctx_prefix) and len(translation) > len(ctx_prefix):
            return ctx_prefix
    if translation.startswith(source) and len(translation) > len(source):
        remainder = translation[len(source):]
        if (' ' in source or '\n' in source) or remainder.startswith(source) or remainder[0].isupper():
            return source
    return None


def has_non_english_source(source: str) -> bool:
    return bool(NON_ENGLISH_SOURCE_RE.search(source))


def self_test() -> None:
    """Verify the semantic detectors catch contamination, placeholders, and non-English source."""
    assert find_contamination_prefix('When enabledCuando está activado', 'Ctx', 'When enabled') == 'When enabled'
    assert find_contamination_prefix('CtxStateEstado actual', 'Ctx', 'State') == 'CtxState'
    assert find_contamination_prefix('StopStoppen', 'Ctx', 'Stop') == 'Stop'
    assert find_contamination_prefix('Liste', 'Ctx', 'List') is None
    assert find_contamination_prefix('Details', 'Ctx', 'Detail') is None
    assert find_contamination_prefix('Estado actual', 'Ctx', 'State') is None
    assert find_contamination_prefix('Downloads', 'Ctx', 'Downloads') is None

    assert placeholder_counts('%1 %1') != placeholder_counts('%1')
    assert placeholder_counts('Media controls') != placeholder_counts('Controles %1')
    assert placeholder_counts('The max is %1.') == placeholder_counts('El máx. es %1.')
    assert placeholder_counts('%n device(s)') == placeholder_counts('%n dispositivo')

    assert has_non_english_source('Configuración')
    assert has_non_english_source('Lixeira')
    assert has_non_english_source('Papierkorb')
    assert not has_non_english_source('Settings')


def validate_catalog(ts_path: Path, lrelease: str) -> tuple[int, set[tuple[str, str, str, bool]]]:
    match = FILENAME_RE.match(ts_path.name)
    assert match, f'Invalid catalog filename (expected punchi_<code>.ts): {ts_path.name}'
    expected_lang = match.group(1)

    raw_bytes = ts_path.read_bytes()
    raw_bytes.decode('utf-8')  # strict UTF-8 check
    tree = ET.fromstring(raw_bytes)
    assert tree.tag == 'TS', f'{ts_path.name}: root element must be <TS>, got <{tree.tag}>'
    assert tree.get('version') == '2.1', f'{ts_path.name}: expected TS version 2.1, got {tree.get("version")!r}'
    actual_lang = tree.get('language')
    assert actual_lang == expected_lang, (
        f'{ts_path.name}: language attribute {actual_lang!r} does not match filename code {expected_lang!r}'
    )

    seen_keys: set[tuple[str, str, str, bool]] = set()
    message_count = 0
    errors: list[str] = []

    for ctx in tree.findall('context'):
        ctx_name = ctx.findtext('name') or ''
        if not ctx_name:
            errors.append(f'{ts_path.name}: context missing <name>')
            continue
        for msg in ctx.findall('message'):
            message_count += 1
            src = msg.findtext('source') or ''
            cmt = msg.findtext('comment') or ''
            is_numerus = msg.get('numerus') == 'yes'
            key = (ctx_name, src, cmt, is_numerus)
            if key in seen_keys:
                errors.append(f'{ts_path.name}: duplicate key {key!r}')
                continue
            seen_keys.add(key)

            if has_non_english_source(src):
                errors.append(f'{ts_path.name}: [{ctx_name}] non-English source text: {src!r}')
                continue

            tr = msg.find('translation')
            if tr is None:
                errors.append(f'{ts_path.name}: [{ctx_name}] missing <translation> for {src!r}')
                continue
            tr_type = tr.get('type')
            if tr_type in ('unfinished', 'vanished', 'obsolete'):
                errors.append(f'{ts_path.name}: [{ctx_name}] {tr_type} translation for {src!r}')
                continue

            src_placeholders = placeholder_counts(src)
            src_tags = html_tags(src)

            if is_numerus:
                forms = tr.findall('numerusform')
                if len(forms) < 2:
                    errors.append(f'{ts_path.name}: [{ctx_name}] expected >=2 numerusform entries for {src!r}')
                    continue
                for idx, form in enumerate(forms):
                    text = form.text or ''
                    if not text.strip():
                        errors.append(f'{ts_path.name}: [{ctx_name}] empty numerusform[{idx}] for {src!r}')
                        continue
                    prefix = find_contamination_prefix(text, ctx_name, src)
                    if prefix:
                        errors.append(
                            f'{ts_path.name}: [{ctx_name}] contaminated numerusform[{idx}] starts with '
                            f'source/context {prefix!r}: {text!r}'
                        )
                        continue
                    if placeholder_counts(text) != src_placeholders:
                        errors.append(
                            f'{ts_path.name}: [{ctx_name}] placeholder mismatch in numerusform[{idx}] '
                            f'for {src!r}: {text!r}'
                        )
                    if html_tags(text) != src_tags:
                        errors.append(
                            f'{ts_path.name}: [{ctx_name}] HTML tag mismatch in numerusform[{idx}] '
                            f'for {src!r}: {text!r}'
                        )
            else:
                text = tr.text or ''
                if not text.strip():
                    errors.append(f'{ts_path.name}: [{ctx_name}] empty translation for {src!r}')
                    continue
                prefix = find_contamination_prefix(text, ctx_name, src)
                if prefix:
                    errors.append(
                        f'{ts_path.name}: [{ctx_name}] contaminated translation starts with '
                        f'source/context {prefix!r}: {text!r}'
                    )
                    continue
                if placeholder_counts(text) != src_placeholders:
                    errors.append(
                        f'{ts_path.name}: [{ctx_name}] placeholder mismatch for {src!r}: {text!r}'
                    )
                if html_tags(text) != src_tags:
                    errors.append(
                        f'{ts_path.name}: [{ctx_name}] HTML tag mismatch for {src!r}: {text!r}'
                    )

    if errors:
        raise AssertionError('\n'.join(errors[:50]))
    assert message_count > 0, f'{ts_path.name}: catalog has no messages'

    # Compile original and a line-shifted copy to verify immunity to line shifts.
    with tempfile.TemporaryDirectory(prefix='punchi-l10n-') as tmp:
        tmp_dir = Path(tmp)
        orig_qm = tmp_dir / 'orig.qm'
        res_orig = subprocess.run(
            [lrelease, '-silent', '-nounfinished', str(ts_path), '-qm', str(orig_qm)],
            capture_output=True, text=True
        )
        assert res_orig.returncode == 0, f'lrelease failed for {ts_path.name}: {res_orig.stderr}'
        assert orig_qm.is_file() and orig_qm.stat().st_size > 0

        shifted_tree = ET.parse(ts_path)
        for loc in shifted_tree.findall('.//location'):
            line_attr = loc.get('line')
            if line_attr and line_attr.isdigit():
                loc.set('line', str(int(line_attr) + 137))
        shifted_ts = tmp_dir / ts_path.name
        shifted_qm = tmp_dir / 'shifted.qm'
        shifted_tree.write(shifted_ts, encoding='utf-8', xml_declaration=True)
        res_shifted = subprocess.run(
            [lrelease, '-silent', '-nounfinished', str(shifted_ts), '-qm', str(shifted_qm)],
            capture_output=True, text=True
        )
        assert res_shifted.returncode == 0, f'lrelease failed on shifted {ts_path.name}: {res_shifted.stderr}'
        assert orig_qm.read_bytes() == shifted_qm.read_bytes(), (
            f'{ts_path.name}: shifting <location> line numbers altered compiled .qm output'
        )

    return message_count, seen_keys


def main() -> int:
    self_test()
    check_no_plasma_i18n()
    lrelease = find_lrelease()
    lupdate = find_lupdate()
    catalogs = sorted((ROOT / 'translations').glob('punchi_*.ts'))
    expected_codes = {'es', 'pt_BR', 'de'}
    found_codes = {FILENAME_RE.match(p.name).group(1) for p in catalogs if FILENAME_RE.match(p.name)}
    missing = expected_codes - found_codes
    assert not missing, f'Missing expected catalog(s): {sorted(missing)}'

    reference_name = None
    reference_keys = None
    total = 0
    for catalog in catalogs:
        count, keys = validate_catalog(catalog, lrelease)
        if reference_keys is None:
            reference_name = catalog.name
            reference_keys = keys
        elif keys != reference_keys:
            only_ref = sorted(reference_keys - keys)[:5]
            only_cur = sorted(keys - reference_keys)[:5]
            raise AssertionError(
                f'Key-set mismatch between {reference_name} and {catalog.name}: '
                f'missing={only_ref!r}, extra={only_cur!r}'
            )
        print(f'OK: {catalog.name} ({count} messages, semantic + line-shift invariant)')
        total += count
    source_keys = extract_source_keys(lupdate)
    assert reference_keys is not None
    missing_from_catalog = sorted(source_keys - reference_keys)
    assert not missing_from_catalog, (
        f'Source string(s) missing from catalogs ({len(missing_from_catalog)}): '
        + repr(missing_from_catalog[:20])
    )
    print(f'OK: source extraction matches catalogs ({len(source_keys)} source keys covered)')
    print(f'Localization contract passed: {len(catalogs)} catalog(s), {total} messages.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
