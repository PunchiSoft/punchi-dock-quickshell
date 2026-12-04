#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure repository instruction text; estimates are not session token telemetry."""
import argparse
from collections import Counter
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Same explicit task inputs at both revisions. References are excluded until read.
FLOWS = {
    'motion': ['branch-baseline', 'modification-cycle', 'animations', 'testing', 'code-review'],
    'feature': ['branch-baseline', 'modification-cycle', 'qml-ui-creation', 'testing', 'code-review'],
    'bug': ['branch-baseline', 'review-cycle', 'control-connection-review', 'testing'],
    'kde': ['branch-baseline', 'modification-cycle', 'kde-integration', 'testing', 'code-review'],
    'publication': ['publication-review', 'preflight-security-review'],
    'documentation': ['branch-baseline', 'documentation'],
    'delivery': ['commit-push-versioning', 'pr-delivery', 'code-review', 'verification-before-completion'],
}
BODY_LIMITS = {'animations': 4600, 'motion-review': 2000, 'testing': 2600,
               'branch-baseline': 2400}


def snapshot(revision=None):
    def git(*args):
        return subprocess.check_output(['git', *args], cwd=ROOT, text=True)
    if revision:
        # Resolve once; no shell expansion or user-controlled option parsing.
        revision = git('rev-parse', '--verify', '--end-of-options', revision + '^{commit}').strip()
        paths = git('ls-tree', '-r', '--name-only', revision, '--', '.agents/skills').splitlines()
        read = lambda path: git('show', revision + ':' + path)
    else:
        paths = [str(path.relative_to(ROOT)) for path in (ROOT / '.agents/skills').rglob('*.md')]
        read = lambda path: (ROOT / path).read_text()
    skills = {}
    for path in sorted(paths):
        if not re.fullmatch(r'\.agents/skills/[^/]+/SKILL\.md', path):
            continue
        text = read(path)
        front = re.match(r'^---\n(.*?)\n---\n', text, re.S)
        if front is None:
            raise ValueError('Missing skill frontmatter: ' + path)
        name = re.search(r'^name: (.+)$', front[1], re.M)[1]
        description = re.search(r'^description: (.+)$', front[1], re.M)[1]
        skills[name] = {'body_chars': len(text[front.end():]),
                        'file_chars': len(text), 'description': description}
    agents = read('AGENTS.md')
    catalog = read('.agents/skills/README.md')
    dependencies = {}
    for row in catalog.splitlines():
        match = re.match(r'\| \[([\w-]+)\]', row)
        if match and 'Depends on' in catalog:
            dependencies[match[1]] = re.findall(r'`([^`]+)`', row.split('|')[-2])
    def flow(names, expand=False):
        selected = set()
        def visit(name):
            if name in selected:
                return
            if name not in skills:
                raise ValueError('Unknown workflow skill: ' + name)
            selected.add(name)
            if expand:
                for dependency in dependencies.get(name, []):
                    visit(dependency)
        for name in names:
            visit(name)
        return {'skills': sorted(selected), 'body_chars': sum(skills[n]['body_chars'] for n in selected)}
    references = {p: len(read(p)) for p in sorted(paths) if '/references/' in p and p.endswith('.md')}
    catalog_chars = sum(len(name) + len(s['description']) for name, s in skills.items())
    return {
        'method': 'Unicode character counts; chars/4 is a heuristic, not tokenizer or session telemetry.',
        'revision': revision or 'working-tree', 'skill_count': len(skills),
        'has_dependency_table': bool(re.search(r'^\|.*Depends on.*\|$', catalog, re.M)),
        'agents_chars': len(agents), 'catalog_name_description_chars': catalog_chars,
        'projected_always_chars': len(agents) + catalog_chars,
        'body_chars': sum(s['body_chars'] for s in skills.values()),
        'reference_chars': sum(references.values()), 'skills': skills,
        'flows': {n: flow(s) for n, s in FLOWS.items()},
        'catalog_dependency_model': {n: flow(s, True) for n, s in FLOWS.items()},
    }



def motion_inventory(revision=None):
    if revision:
        commit = subprocess.check_output(['git', 'rev-parse', '--verify', '--end-of-options',
                                          revision + '^{commit}'], cwd=ROOT, text=True).strip()
        paths = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', commit,
                                         '--', 'components', 'modules'], cwd=ROOT, text=True).splitlines()
        read = lambda path: subprocess.check_output(['git', 'show', commit + ':' + path], cwd=ROOT, text=True)
    else:
        paths = [str(p.relative_to(ROOT)) for directory in ('components', 'modules')
                 for p in (ROOT / directory).rglob('*.qml')]
        read = lambda path: (ROOT / path).read_text()
    symbols = Counter()
    files = set()
    for path in paths:
        if not path.endswith('.qml'):
            continue
        found = re.findall(r'\bEasing\.(\w+)', read(path))
        if found:
            symbols.update(found)
            files.add(path)
    return {'method': 'Lexical inventory, including comments; not a semantic defect classifier.',
            'symbols': dict(sorted(symbols.items())), 'total': sum(symbols.values()),
            'files': len(files), 'non_bezier_selectors': sum(v for k, v in symbols.items() if k != 'BezierSpline')}


def validate(data):
    errors = []
    required = {'animations', 'motion-review'}
    retired = {'fluid-motion', 'animation-performance', 'motion-design',
               'morph-transition', 'surface-effects'}
    if not required.issubset(data['skills']) or retired.intersection(data['skills']):
        errors.append('Motion must keep two entry points; specialist detail belongs in references')
    if data['has_dependency_table']:
        errors.append('Catalog must route by triggers, not a recursive dependency table')
    for name, skill in data['skills'].items():
        if len(skill['description']) > 140:
            errors.append(name + ': description exceeds 140 characters')
        if skill['body_chars'] > BODY_LIMITS.get(name, 10000):
            errors.append(name + ': body exceeds its character budget')
    for field, limit in [('projected_always_chars', 16000), ('body_chars', 112000)]:
        if data[field] > limit:
            errors.append(f'{field}: {data[field]} > {limit}')
    for name, flow in data['flows'].items():
        if flow['body_chars'] > 18000:
            errors.append(name + ': workflow exceeds 18000 body characters')
        if flow != data['catalog_dependency_model'][name]:
            errors.append(name + ': catalog recursively expands the workflow')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--revision', help='Read a committed snapshot instead of the working tree.')
    parser.add_argument('--json', action='store_true', help='Emit exact measurements as JSON.')
    parser.add_argument('--check', action='store_true', help='Enforce repository context budgets.')
    args = parser.parse_args()
    try:
        data = snapshot(args.revision)
        data['motion_inventory'] = motion_inventory(args.revision)
        if args.json:
            print(json.dumps(data, indent=2))
        else:
            print(data['method'])
            print(f"Skills: {data['skill_count']}; always-loaded projection: {data['projected_always_chars']} chars")
            print(f"Bodies: {data['body_chars']} chars; optional references: {data['reference_chars']} chars")
            for name, flow in data['flows'].items():
                print(f"{name}: {len(flow['skills'])} skills, {flow['body_chars']} body chars (~{flow['body_chars']/4:.0f} tokens)")
        errors = validate(data) if args.check else []
        for error in errors:
            print('FAIL: ' + error)
        return bool(errors)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print('Audit failed: ' + str(error))
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
