#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep UI easing declarations in the shared profile, without a legacy baseline."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
PROFILE = ROOT / 'config/PunchiMotion.js'
TOKENS = re.compile(r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')


def violations(text):
    # Comments and strings are evidence/documentation, not executed declarations.
    code = TOKENS.sub(lambda match: re.sub(r'[^\n]', ' ', match[0]), text)
    findings = []
    patterns = (
        (r'\bEasing\s*\.\s*(?!BezierSpline\b)\w+', 'native curve outside shared profile'),
        (r'\bbezierCurve\s*:\s*\[', 'inline bezier array'),
        (r'\beasing\s*\.\s*type\s*:\s*[+-]?(?:\d|\.\d)', 'numeric easing type'),
        (r'\beasing\s*\{[^}]*?\btype\s*:\s*[+-]?(?:\d|\.\d)', 'numeric grouped easing type'),
        (r'\beasing\s*\.\s*(?:amplitude|period)\s*:\s*[+-]?(?:\d|\.\d)', 'local elastic parameter'),
        (r'\beasing\s*\{[^}]*?\b(?:amplitude|period)\s*:\s*[+-]?(?:\d|\.\d)', 'local grouped elastic parameter'),
    )
    for pattern, message in patterns:
        for match in re.finditer(pattern, code):
            findings.append((code.count('\n', 0, match.start()) + 1, message))
    for match in re.finditer(r'\bbezierCurve\s*:\s*([^\n;}]*'
                             r'(?:\n[ \t]*[?:][^\n;}]*)*)', code):
        expression = match[1]
        # Deliberately support direct selection or a simple state-dependent
        # ternary. Arbitrary JavaScript must not mutate or transform a profile.
        token = r'PunchiMotion\.(?:enter|exit|move|drawer|ease)'
        selection = rf'(?:{token}|[^?:]+\?\s*{token}\s*:\s*{token})'
        if not re.fullmatch(selection, expression.strip(), re.S):
            findings.append((code.count('\n', 0, match.start()) + 1,
                             'bezier declaration must select a shared curve token'))
    return findings


class MotionContract(unittest.TestCase):
    def test_production_sources_use_the_shared_profile(self):
        findings = []
        for directory in ('components', 'modules', 'services', 'adapters', 'config'):
            for path in sorted((ROOT / directory).rglob('*')):
                if path.suffix not in ('.qml', '.js') or path == PROFILE:
                    continue
                text = path.read_text()
                findings.extend(f'{path.relative_to(ROOT)}:{line}: {reason}'
                                for line, reason in violations(text))
                if 'PunchiMotion.' in text:
                    imports = re.findall(r'^\.?import "([^"]+)" as PunchiMotion\s*$', text, re.M)
                    if len(imports) != 1 or (path.parent / imports[0]).resolve() != PROFILE:
                        findings.append(f'{path.relative_to(ROOT)}: shared profile alias must resolve to {PROFILE.relative_to(ROOT)}')
        self.assertFalse(findings, '\n' + '\n'.join(findings))

    def test_guard_rejects_inline_and_local_profiles(self):
        for source in (
            'easing.type: Easing.OutCubic',
            'easing.type: open ? Easing.OutBack : Easing.BezierSpline',
            'easing.bezierCurve:\n [0.2, 0, 0.5, 1, 1, 1]',
            'easing { bezierCurve: [0, 0, 1, 1, 1, 1] }',
            'easing.bezierCurve: localCurve',
            'easing.bezierCurve: open ? PunchiMotion.enter : [0,0,1,1,1,1]',
            'easing.type: 6',
            'easing { type: 6 }',
            'easing.amplitude: 0.75',
            'easing.amplitude: .75',
            'easing.period: -0.45',
            'easing { amplitude: 0.75; period: 0.45 }',
            'easing { period: .45 }',
            'easing.bezierCurve: open ? PunchiMotion.enter : localCurve',
            'easing.bezierCurve: PunchiMotion.enter.concat(extraValues)',
        ):
            with self.subTest(source=source):
                self.assertTrue(violations(source))

    def test_guard_accepts_profile_selection_and_ignores_documentation(self):
        self.assertFalse(violations('''
// Old profile: Easing.OutCubic
/* easing.bezierCurve: [0, 0, 1, 1] */
property string explanation: "Easing.OutQuad"
easing.type: Easing.BezierSpline
easing.bezierCurve: open ? PunchiMotion.enter : PunchiMotion.exit
easing.bezierCurve: state === \"closing\"
    ? PunchiMotion.exit : PunchiMotion.enter
easing.type: PunchiMotion.referenceOutElastic
easing.amplitude: PunchiMotion.expansionElasticAmplitude
'''))


if __name__ == '__main__':
    unittest.main()
