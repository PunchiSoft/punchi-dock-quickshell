#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Ensure every persisted setting key is observed by the store and live editor."""
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
SETTINGS = ROOT / 'config/PunchiShellSettings.qml'
STORE = ROOT / 'services/PunchiSettingsStore.qml'
EDITOR = ROOT / 'services/PunchiSettingsEditService.qml'
HANDLER_RE = re.compile(r'\bfunction on([A-Z][A-Za-z0-9]*)Changed\s*\(')


def snapshot_keys(text: str) -> set[str]:
    match = re.search(r'function snapshot\(\): var \{\s*return \{([^}]+)\}', text, re.S)
    assert match, 'Could not locate snapshot() in PunchiShellSettings.qml'
    keys = set()
    for token in match.group(1).split(','):
        token = token.strip()
        if ':' in token:
            token = token.split(':', 1)[0].strip()
        if token and token != 'version':
            keys.add(token)
    assert keys, 'snapshot() returned no editable keys'
    return keys


def observed_keys(text: str) -> set[str]:
    return {name[0].lower() + name[1:] for name in HANDLER_RE.findall(text)}


def main() -> int:
    expected = snapshot_keys(SETTINGS.read_text(encoding='utf-8'))
    for label, path in (('PunchiSettingsStore.qml', STORE),
                        ('PunchiSettingsEditService.qml', EDITOR)):
        actual = observed_keys(path.read_text(encoding='utf-8'))
        missing = sorted(expected - actual)
        stale = sorted(actual - expected)
        assert not missing, f'{label} is missing on<Key>Changed handlers for: {missing}'
        assert not stale, f'{label} has stale on<Key>Changed handlers not in snapshot(): {stale}'
    print(f'Settings persistence contract: {len(expected)}/{len(expected)} keys covered '
          'in PunchiSettingsStore and PunchiSettingsEditService.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
