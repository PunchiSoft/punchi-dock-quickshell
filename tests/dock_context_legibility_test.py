#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render both dock context menus and assert their shared row contract.

The fixture places the production PunchiDockContextContent in a real Quickshell
window. This test reads the resolved geometry it reports and compares the
text-shadow states; sharpness itself needs visual inspection, so the rendered
frames still matter beyond a green assertion.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

SHADOW_OPACITY = 0.5625


def run_fixture(root, images):
    source = Path(tempfile.mkdtemp(prefix='punchi-context-source-', dir=images.parent))
    for name in ('components', 'config', 'adapters', 'modules', 'services'):
        shutil.copytree(root / name, source / name)
    fixture = (root / 'tests/runtime/dock-context-legibility/shell.qml').read_text()
    (source / 'shell.qml').write_text(fixture.replace('../../../', ''))
    env = os.environ.copy()
    env['PUNCHI_CTX_IMAGES'] = str(images)
    env.setdefault('QT_QPA_PLATFORMTHEME', 'kde')
    env.setdefault('QT_NO_XDG_DESKTOP_PORTAL', '1')
    env.setdefault('QS_DISABLE_CRASH_HANDLER', '1')
    config = Path(env.setdefault('XDG_CONFIG_HOME', str(source / 'config-home')))
    config.mkdir(parents=True, exist_ok=True)
    globals_file = config / 'kdeglobals'
    if not globals_file.exists():
        globals_file.write_text(
            '[General]\nfont=Noto Sans,10,-1,5,50,0,0,0,0,0\n'
            '[Colors:Window]\nBackgroundNormal=230,233,239\nForegroundNormal=76,79,105\n')
    process = subprocess.Popen(['qs', '--path', str(source), '--no-color'], env=env,
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               text=True, bufsize=1)
    output = []
    snapshot = None
    try:
        for line in process.stdout:
            output.append(line)
            match = re.search(r'PUNCHI_CTX_DONE (\{.*\})', line)
            if match:
                snapshot = json.loads(match[1])
                break
        process.wait(timeout=10)
    finally:
        process.terminate()
        try:
            process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
        shutil.rmtree(source, ignore_errors=True)
    assert snapshot is not None, ''.join(output)
    unexpected = [line for line in output
                  if re.search(r'\bWARN\b|\bERROR\b', line)
                  and 'PUNCHI_CTX_DONE' not in line]
    assert not unexpected, ''.join(unexpected)
    return snapshot, output


def check_rows(snapshot):
    units = snapshot['units']
    theme = snapshot['theme']
    samples = snapshot['samples']
    assert [sample['dockBackground'] for sample in samples] == \
        [True, True, False, False, False, False], samples
    assert samples[0]['textShadow'] is True and samples[1]['textShadow'] is False
    assert samples[2]['textShadow'] is True and samples[3]['textShadow'] is False
    expected = {
        True: ['dockAutoHideAction', 'dockMagnificationAction',
               'dockPositionSubmenu', 'configureDockAction'],
        False: ['desktopAction-new-window', 'desktopAction-open-terminal',
                'moveToDesktopSubmenu', 'moreWindowActionsSubmenu',
                'closeWindowAction', 'unpinDockAction', 'configureDockAction'],
    }
    for sample in samples:
        names = [row['name'] for row in sample['rows']]
        assert names == expected[sample['dockBackground']], (sample['capture'], names)
        for row in sample['rows']:
            assert not row.get('missing'), (sample['capture'], row['name'])
            assert row['visible'], (sample['capture'], row['name'])
            assert row['fontFamily'] == theme['fontFamily'], (sample['capture'], row)
            assert row['iconBoxWidth'] == units['iconSmall'], (sample['capture'], row)
            assert row['iconBoxHeight'] == units['iconSmall'], (sample['capture'], row)
            assert row['spacing'] == units['smallSpacing'] * 2, (sample['capture'], row)
            assert row['leftPadding'] == units['smallSpacing'] * 2, (sample['capture'], row)
            assert row['topPadding'] == units['smallSpacing'], (sample['capture'], row)
            assert row['labelElideRight'] and row['labelNoWrap'], (sample['capture'], row)
            assert row['shadowEnabled'] == sample['textShadow'], (sample['capture'], row)
            if sample['textShadow']:
                assert abs(row['shadowOpacity'] - SHADOW_OPACITY) < 1e-6, row
    # The submenu states add rows inside the same balloon.
    assert samples[4]['contentHeight'] > samples[3]['contentHeight'], samples[3:5]
    assert samples[5]['contentHeight'] > samples[3]['contentHeight'], (samples[3], samples[5])
    assert snapshot['menu']['width'] > 0 and snapshot['menu']['height'] > 0


def check_images(samples, images, shadow_available):
    for sample in samples:
        path = images / f"{sample['capture']}.png"
        assert path.is_file() and path.stat().st_size > 1000, path
    if not shadow_available:
        # The offscreen software renderer cannot composite the MultiEffect
        # shadow; the real-session capture compares those frames.
        return
    try:
        from PIL import Image, ImageChops, ImageStat
    except ImportError:
        # Pillow is only needed for the optional pixel comparison on a real
        # session; the headless CI runs this contract without it.
        print('Pillow is unavailable; the rendered shadow diff was skipped.')
        return
    for on, off in (('dock-background-shadow-on', 'dock-background-shadow-off'),
                    ('app-menu-shadow-on', 'app-menu-shadow-off')):
        with Image.open(images / f'{on}.png') as first, Image.open(images / f'{off}.png') as second:
            assert first.size == second.size, (on, first.size, second.size)
            delta = ImageChops.difference(first.convert('RGB'), second.convert('RGB'))
            assert sum(ImageStat.Stat(delta).sum) > 0, f'{on} and {off} rendered identically'


def main():
    root = Path(__file__).resolve().parents[1]
    captures = None
    if sys.argv[1:] == ['--capture']:
        assets = root / 'docs-private/records/assets/reviews/dock-context-legibility'
        assets.mkdir(parents=True, exist_ok=True)
        captures = Path(tempfile.mkdtemp(prefix='preview-', dir=assets))
    with tempfile.TemporaryDirectory(prefix='punchi-context-legibility-') as temporary:
        images = Path(temporary) / 'images'
        images.mkdir()
        snapshot, output = run_fixture(root, images)
        check_rows(snapshot)
        shadow_available = snapshot['samples'][0]['rows'][0]['shadowAvailable']
        check_images(snapshot['samples'], images, shadow_available)
        if captures:
            for sample in snapshot['samples']:
                shutil.copy2(images / f"{sample['capture']}.png",
                             captures / f"{sample['capture']}.png")
            (captures / 'metrics.json').write_text(json.dumps(snapshot, indent=2) + '\n')
            print(f'Context menu evidence: {captures}')
    print('Dock context menus: both variants keep the system font, small icon box, '
          'themed padding, one-line elide and the shared shadow state.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
