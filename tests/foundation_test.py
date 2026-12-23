#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check portable documentation links, the skill catalog, and skill budgets."""

from pathlib import Path
import re
import subprocess
import sys

NAME_PATTERN = re.compile(r'^[a-z0-9]+(?:-[a-z0-9]+)*$')
DESCRIPTION_LIMIT = 140
SKILL_LINE_LIMIT = 500
CATALOG_ROW = re.compile(r'^\| \[([a-z0-9-]+)\]\(([a-z0-9-]+)/SKILL\.md\)', re.M)
REFERENCE_TARGET = re.compile(r'(\.\./)?references/[\w./-]+\.md')
PUBLISHED_FILES = ('README.md', 'README.es.md', 'AGENTS.md', 'CONTRIBUTING.md',
                   'SUPPORT.md', 'SECURITY.md', 'NOTICE.md', 'CODE_OF_CONDUCT.md',
                   'CHANGELOG.md')


def check_skill(skill, catalog):
    content = skill.read_text()
    frontmatter = re.match(r'^---\n(.*?)\n---\n', content, re.S)
    assert frontmatter, f'Missing frontmatter: {skill}'
    name = re.search(r'^name: (.+)$', frontmatter[1], re.M)
    description = re.search(r'^description: (.+)$', frontmatter[1], re.M)
    license_field = re.search(r'^license: (\S.+)$', frontmatter[1], re.M)
    assert name and name[1] == skill.parent.name and description
    # Reuse of a skill depends on its license notice travelling with it.
    assert license_field, f'Missing license field: {skill}'
    directory = skill.parent.name
    assert NAME_PATTERN.fullmatch(directory) and len(directory) <= 64, f'Invalid skill name: {directory}'
    assert len(description[1]) <= DESCRIPTION_LIMIT, f'Description over budget: {skill}'
    assert 'Use when' in description[1], f'Description lacks a "Use when" clause: {skill}'
    body = content[frontmatter.end():]
    assert len(body.splitlines()) <= SKILL_LINE_LIMIT, f'Skill body over budget: {skill}'
    assert body.lstrip('\n').startswith('# '), f'Skill body must start with a level-1 title: {skill}'
    for target in re.findall(r'\]\(([^)]+)\)', content):
        if 'references/' in target:
            assert REFERENCE_TARGET.fullmatch(target), \
                f'Reference must be one level deep or shared: {skill}: {target}'
    assert f'({directory}/SKILL.md)' in catalog, f'Missing catalog entry: {directory}'


def check_docs_public(root):
    """Every published section has an index, every page is reachable, and no
    published page links into the ignored private record."""
    docs = root / 'docs-public'
    index = docs / 'README.md'
    index_text = index.read_text()
    published = [root / name for name in PUBLISHED_FILES]
    for document in [*published, *sorted(docs.rglob('*.md'))]:
        for match in re.findall(r'\]\(([^)]+)\)|src="([^"]+)"', document.read_text()):
            target = next(value for value in match if value)
            assert 'docs-private' not in target, \
                f'Published documentation links into the private record: {document}: {target}'
    for section in sorted(path for path in docs.iterdir() if path.is_dir()):
        assert (section / 'README.md').is_file(), f'Missing documentation index: {section}'
        assert f'({section.name}/README.md)' in index_text, \
            f'Documentation section not linked from the index: {section.name}'
    for document in sorted(docs.rglob('*.md')):
        if document == index or document.name == 'README.md':
            continue
        section_index = document.parent / 'README.md'
        assert section_index.is_file(), f'Missing index for documentation page: {document}'
        assert f'({document.name})' in section_index.read_text(), \
            f'Documentation page not linked from its index: {document}'


def own_markdown_files(directory: Path):
    """Yield repository-owned Markdown files under directory, skipping any
    nested external Git checkouts (such as local reference clones)."""
    if not directory.is_dir():
        return
    for path in sorted(directory.rglob('*.md')):
        rel_parents = path.relative_to(directory).parents
        if any((directory / parent / '.git').exists() for parent in rel_parents if parent != Path('.')):
            continue
        yield path


def main():
    root = Path(__file__).resolve().parents[1]
    skills = sorted((root / '.agents/skills').glob('*/SKILL.md'))
    catalog = (root / '.agents/skills/README.md').read_text()
    for skill in skills:
        check_skill(skill, catalog)
    check_docs_public(root)
    # The outbound reuse statement lives in the catalog, not in every skill.
    assert re.search(r'^## Reuse and attribution$', catalog, re.M), \
        'Missing "Reuse and attribution" section in .agents/skills/README.md'
    catalogued = [entry[0] for entry in CATALOG_ROW.findall(catalog)]
    assert catalogued == sorted(catalogued), 'Skill catalog is not in alphabetical order'
    assert catalogued == [skill.parent.name for skill in skills], \
        'Skill catalog does not match the skill directories'
    links = 0
    for path in [*(root / name for name in PUBLISHED_FILES),
                 *sorted((root / 'docs-public').rglob('*.md')),
                 *own_markdown_files(root / 'docs-private'),
                 *sorted((root / '.agents').rglob('*.md'))]:
        content = path.read_text()
        assert all(line == line.rstrip() for line in content.splitlines()), path
        for match in re.findall(r'\[[^\]]*\]\(([^)]+)\)|src="([^"]+)"', content):
            target = next(value for value in match if value)
            if re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:', target) or target.startswith('#'):
                continue
            resolved = (path.parent / target.split('#', 1)[0]).resolve()
            assert resolved.is_relative_to(root) and resolved.exists(), f'Broken link: {path}: {target}'
            links += 1
    subprocess.run([sys.executable, str(root / 'scripts-dev/audit-agent-context.py'), '--check'],
                   check=True)
    print(f'Foundation: {len(skills)} skills, trigger clauses, budgets and {links} local links passed.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
