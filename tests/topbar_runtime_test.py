#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Observe the top panel on a real KWin: mount, reservation and teardown.

The probe owns a temporary profile and XDG tree, connects to the existing
compositor through the socket the isolated runner exposes, and never changes
the user's Plasma configuration or panels. It asserts only layer-shell and IPC
state; visual appearance is a separate, manual observation.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time


def ipc(config, method, *arguments):
    command = ['qs', 'ipc', '--path', str(config), 'call', 'topbar', method]
    command.extend(str(argument) for argument in arguments)
    return subprocess.run(command, capture_output=True, text=True, timeout=3)


def main():
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='punchi-topbar-runtime-') as directory:
        config = Path(directory)
        for name in ('modules', 'components', 'config', 'services', 'adapters'):
            shutil.copytree(root / name, config / name)
        pragmas = '\n'.join(line for line in (root / 'shell.qml').read_text().splitlines()
                            if line.startswith('//@ pragma '))
        (config / 'shell.qml').write_text(pragmas + '''
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtTest
import Quickshell
import Quickshell.Io
import org.kde.kirigami as Kirigami
import "config"
import "services"
import "modules/topbar"
ShellRoot {
    id: shell
    PunchiShellSettings { id: settings }
    readonly property TestEvent inputEvents: TestEvent {}
    FloatingWindow {
        id: inputTarget
        visible: false
        implicitWidth: 300
        implicitHeight: 100
        title: "Punchi owned input probe"
        TextField {
            id: targetEditor
            anchors.fill: parent
        }
    }

    PunchiMenuController { id: menuController }
    readonly property var topBarServices: topBarHost.runtimeItem?.ownedServices ?? null
    property var originalAirplane: null
    QtObject {
        id: absentMediaProvider
        readonly property var players: []
        readonly property int count: 0
        function playbackStatus(player): string { return "stopped" }
    }
    QtObject {
        id: playingMediaProvider
        readonly property var playerObj: QtObject {
            readonly property string identity: "Controlled Test Player"
            readonly property string desktopEntry: "test-player"
            readonly property string trackTitle: "Controlled Track"
            readonly property string trackArtist: "Test Artist"
            readonly property string trackAlbum: ""
            readonly property string trackArtUrl: ""
            readonly property bool isPlaying: true
            readonly property bool canControl: true
            readonly property bool canPlay: true
            readonly property bool canPause: true
            readonly property bool canGoNext: false
            readonly property bool canGoPrevious: false
            readonly property bool canSeek: false
            readonly property real length: 0
            readonly property real position: 0
        }
        readonly property var players: [playerObj]
        readonly property int count: 1
        function playbackStatus(player): string { return player ? "playing" : "stopped" }
    }
    QtObject {
        id: desktopFixture
        property bool available: true
        property bool desktopPreviewsRequested: false
        property string activeDesktop: "work"
        readonly property var virtualDesktops: [
            {id: "work", current: activeDesktop === "work"},
            {id: "other", current: activeDesktop === "other"}
        ]
        readonly property var activities: []
    }
    PunchiTopBarHost {
        id: topBarHost
        settings: settings
        menuController: menuController
        screens: Quickshell.screens
        runningApplications: desktopFixture
        primaryScreenName: ""
    }
    Component.onCompleted: settings.topBarEnabled = true
    function viewFor(bar): var {
        if (!bar) return null
        for (const child of bar.contentItem.children)
            if (child.objectName === "topBarView") return child
        return null
    }
    function namedItem(item, name): var {
        if (!item) return null
        if (item.objectName === name) return item
        for (const child of item.children || []) {
            const found = shell.namedItem(child, name)
            if (found) return found
        }
        return null
    }
    IpcHandler {
        target: "topbar"
        function enable(): bool { settings.topBarEnabled = true; return true }
        function disable(): bool { settings.topBarEnabled = false; return true }
        function rememberAirplane(): bool {
            shell.originalAirplane = shell.topBarServices?.airplaneMode ?? null
            return shell.originalAirplane !== null
        }
        function mode(value: string): bool {
            settings.topBarVisibility = value
            return true
        }
        function overMenu(value: string): bool {
            settings.topBarOverMenu = value === "true"
            return true
        }
        function mapMenu(value: string): bool {
            if (topBarHost.instances.length === 0) return false
            menuController.setMapped(topBarHost.instances[0].screenKey, value === "true")
            return true
        }
        function panelScreenMode(value: string): bool {
            settings.topBarScreenMode = value
            return true
        }
        function selectFirstScreen(): bool {
            if (Quickshell.screens.length === 0) return false
            settings.topBarSelectedScreens = [Quickshell.screens[0].name]
            settings.topBarScreenMode = "selected"
            return true
        }
        function selectDesktop(value: string): bool {
            settings.topBarSelectedDesktops = ["work"]
            settings.topBarDesktopMode = "selected"
            desktopFixture.activeDesktop = value
            return true
        }
        function openCalendar(): bool {
            if (topBarHost.instances.length === 0) return false
            for (const child of topBarHost.instances[0].contentItem.children) {
                const view = child as PunchiTopBarView
                if (view !== null) {
                    view.openCalendar()
                    return true
                }
            }
            return false
        }
        function setControlCenter(mode: string, custom: string, scale: string): bool {
            if (topBarHost.instances.length === 0) return false
            settings.controlCenterMode = mode
            settings.controlCenterCustom = custom === "true"
            settings.controlCenterScale = Number(scale)
            return true
        }
        function openControls(): bool {
            if (topBarHost.instances.length === 0) return false
            const view = shell.viewFor(topBarHost.instances[0])
            if (!view) return false
            view.openQuickControls()
            return true
        }
        function closeControls(): bool {
            if (topBarHost.instances.length === 0) return false
            const view = shell.viewFor(topBarHost.instances[0])
            if (!view) return false
            view.closePopups()
            return true
        }
        function setLayout(value: string): bool {
            // Geometry checks explicitly retain the centre media destination;
            // live Automatic placement is covered by the component regression.
            settings.panelItemModes = {media: "hidden"}
            settings.controlCenterLayout = value
            return true
        }
        function openVolumeEntry(): bool {
            const view = shell.viewFor(topBarHost.instances[0])
            if (!view) return false
            settings.panelItemModes = {volume: "shown"}
            view.openEntry("volume", shell.namedItem(view, "panelIndicator-volume"))
            return true
        }
        function pin(value: bool): bool { settings.controlCenterKeepOpen = value; return true }
        function showInputTarget(): bool {
            targetEditor.text = ""
            inputTarget.visible = true
            Qt.callLater(function() { inputTarget.contentItem.Window.window.requestActivate() })
            return true
        }
        function typeInInputTarget(): bool {
            return shell.inputEvents.mouseClick(targetEditor, 20, 20, Qt.LeftButton, Qt.NoModifier, -1)
                && shell.inputEvents.keyClick(Qt.Key_X, Qt.NoModifier, -1)
        }
        function hideInputTarget(): bool { inputTarget.visible = false; return true }

        function setSections(): bool {
            settings.panelItemModes = {wifi: "hidden", media: "shown"}
            settings.panelShowAll = true
            return true
        }
        function resetSections(): bool {
            settings.panelItemModes = ({})
            settings.panelShowAll = false
            return true
        }
        function setMediaFixture(mode: string): bool {
            const services = shell.topBarServices
            if (!services) return false
            if (mode === "absent")
                services.media.provider = absentMediaProvider
            else if (mode === "playing")
                services.media.provider = playingMediaProvider
            else
                services.media.provider = Qt.binding(() => services?.mediaProvider ?? null)
            return true
        }
        function setClock(timeFormat: string, dateFormat: string): bool {
            settings.topBarClockTimeFormat = timeFormat
            settings.topBarClockDateFormat = dateFormat
            return true
        }
        function clockState(): string {
            const bar = topBarHost.instances.length > 0 ? topBarHost.instances[0] : null
            const view = shell.viewFor(bar)
            if (!bar || !view) return JSON.stringify({available: false})
            return JSON.stringify({available: true,
                timeFormat: view.clockTimeFormat, dateFormat: view.clockDateFormat,
                precision: topBarServices.clock.precision,
                secondsPrecision: topBarServices.clock.precision === SystemClock.Seconds,
                text: view.clockText, full: view.clockFullText,
                brief: view.clockBriefText, timeOnly: view.clockTimeOnlyText,
                timeText: view.timeText, showDate: view.showDate,
                accessibleName: view.clockAccessibleName})
        }
        function setMenuButton(icon: string, showText: string, text: string): bool {
            if (topBarHost.instances.length === 0) return false
            settings.topBarMenuButtonIcon = icon
            settings.topBarMenuButtonShowText = showText === "true"
            settings.topBarMenuButtonText = text
            return true
        }
        function menuButtonState(): string {
            const bar = topBarHost.instances.length > 0 ? topBarHost.instances[0] : null
            const view = shell.viewFor(bar)
            if (!bar || !view) return JSON.stringify({available: false})
            const button = view.menuButton
            return JSON.stringify({available: true,
                icon: view.menuButtonIcon,
                effectiveIcon: view.effectiveMenuButtonIcon,
                label: view.menuButtonLabel,
                showText: view.menuButtonShowText,
                maximumLabelWidth: view.menuButtonMaximumLabelWidth,
                button: button ? {text: button.text, showLabel: button.showLabel,
                    iconName: button.iconName, fallbackIconName: button.fallbackIconName,
                    accessibleName: button.Accessible.name, width: button.width,
                    height: button.height, enabled: button.enabled} : null})
        }
        function controlState(): string {
            const bar = topBarHost.instances.length > 0 ? topBarHost.instances[0] : null
            const view = shell.viewFor(bar)
            if (!bar || !view) return JSON.stringify({available: false})
            const popup = view.visiblePopup
            const size = view.controlCenterSize
            const viewport = shell.namedItem(popup ? popup.contentItem : null, "topBarEntryContent")
            const loaded = viewport ? viewport.loadedControl : null
            const wifi = shell.namedItem(popup ? popup.contentItem : null, "topBarWifiSection")
            const media = shell.namedItem(popup ? popup.contentItem : null, "topBarMediaSection")
            return JSON.stringify({available: true,
                layout: view.controlCenterLayout, split: size.split,
                entryId: view.entryId,
                audioMixerAvailable: !!(view.audioMixer && view.audioMixer.available),
                entryContent: viewport ? {width: viewport.width, height: viewport.height,
                    controlWidth: loaded ? loaded.width : 0, controlHeight: loaded ? loaded.height : 0} : null,
                anchorName: popup && popup.anchorItem ? popup.anchorItem.objectName : "",
                keepOpen: view.controlCenterKeepOpen,
                inputTargetActive: inputTarget.contentItem.Window.active,
                inputTargetText: targetEditor.text,
                barActive: bar.contentItem.Window.active,
                primaryWidth: size.primaryWidth,
                wifiVisible: wifi ? wifi.visible : null,
                mediaVisible: media ? media.visible : null,
                mode: view.controlCenterMode, custom: view.controlCenterCustom,
                scale: view.controlCenterScale, gridUnit: Kirigami.Units.gridUnit,
                width: view.controlCenterWidth,
                workArea: {x: view.workArea.x, y: view.workArea.y,
                    width: view.workArea.width, height: view.workArea.height},
                headerHeight: shell.namedItem(popup ? popup.contentItem : null, "controlCenterHeader")
                    ? shell.namedItem(popup.contentItem, "controlCenterHeader").implicitHeight + Kirigami.Units.smallSpacing : 0,
                size: {mode: size.mode, resolvedMode: size.resolvedMode,
                    popupWidth: size.popupWidth, maximumContentHeight: size.maximumContentHeight,
                    fillHeight: size.fillHeight, singleColumn: size.singleColumn},
                popup: popup ? {x: popup.x, y: popup.y, width: popup.width, height: popup.height,
                    primaryWidth: popup.primaryWidth, maximumContentHeight: popup.maximumContentHeight,
                    availableLeft: popup.availableLeft, availableRight: popup.availableRight,
                    availableBottom: popup.availableBottom, anchorBottomY: popup.anchorBottomY,
                    tailHeight: popup.tailHeight, inset: popup.inset,
                    screenMargin: popup.screenMargin} : null,
                bar: {height: bar.height, reserved: bar.reservedHeight,
                    exclusiveZone: bar.exclusiveZone,
                    screenWidth: bar.screen ? bar.screen.width : 0,
                    screenHeight: bar.screen ? bar.screen.height : 0}})
        }
        function state(): string {
            const result = []
            for (let index = 0; index < topBarHost.instances.length; ++index) {
                const bar = topBarHost.instances[index]
                result.push({
                    screen: bar.screenKey,
                    visible: bar.visible,
                    width: bar.width,
                    height: bar.height,
                    reserved: bar.reservedHeight,
                    exclusiveZone: bar.exclusiveZone,
                    barShown: bar.barShown,
                    popupOpen: bar.popupOpen,
                    topBarVisible: menuController.topBarVisible(bar.screenKey),
                    topBarHeight: menuController.topBarEffectiveHeight(bar.screenKey),
                    screenWidth: bar.screen ? bar.screen.width : 0,
                    screenHeight: bar.screen ? bar.screen.height : 0
                })
            }
            return JSON.stringify({enabled: settings.topBarEnabled,
                screenCount: Quickshell.screens.length, count: result.length, bars: result,
                memoryBusy: topBarHost.effectiveMemoryControl.busy,
                servicesLoaded: shell.topBarServices !== null,
                airplaneRetained: !!shell.originalAirplane && (shell.topBarServices !== null
                    ? shell.topBarServices.airplaneMode === shell.originalAirplane
                    : shell.originalAirplane.network === null && shell.originalAirplane.bluetooth === null),
                publishedScreens: Object.keys(menuController.topBarStates)})
        }
    }
}
''')
        env = os.environ.copy()
        env.pop('QT_QUICK_CONTROLS_STYLE', None)
        env['QT_NO_XDG_DESKTOP_PORTAL'] = '1'
        log_path = config / 'runtime.log'
        with log_path.open('w') as log:
            process = subprocess.Popen(['qs', '--path', str(config), '--no-color'],
                                       env=env, stdout=log, stderr=log)
            try:
                def state_when(predicate):
                    deadline = time.monotonic() + 8
                    while time.monotonic() < deadline:
                        result = ipc(config, 'state')
                        if result.returncode == 0:
                            try:
                                state = json.loads(result.stdout)
                            except json.JSONDecodeError:
                                state = None
                            if state is not None and predicate(state):
                                return state
                        if process.poll() is not None:
                            raise RuntimeError(log_path.read_text())
                        time.sleep(0.03)
                    raise RuntimeError(log_path.read_text() + '\nTop panel probe timed out.')

                def control_state_when(predicate):
                    deadline = time.monotonic() + 8
                    state = None
                    while time.monotonic() < deadline:
                        result = ipc(config, 'controlState')
                        if result.returncode == 0:
                            try:
                                state = json.loads(result.stdout)
                            except json.JSONDecodeError:
                                state = None
                            if state is not None and predicate(state):
                                return state
                        if process.poll() is not None:
                            raise RuntimeError(log_path.read_text())
                        time.sleep(0.03)
                    raise RuntimeError(log_path.read_text() + '\nControl centre probe timed out: '
                                       + json.dumps(state))

                def clock_state_when(predicate):
                    deadline = time.monotonic() + 8
                    state = None
                    while time.monotonic() < deadline:
                        result = ipc(config, 'clockState')
                        if result.returncode == 0:
                            try:
                                state = json.loads(result.stdout)
                            except json.JSONDecodeError:
                                state = None
                            if state is not None and state.get('available') and predicate(state):
                                return state
                        if process.poll() is not None:
                            raise RuntimeError(log_path.read_text())
                        time.sleep(0.03)
                    raise RuntimeError(log_path.read_text() + '\nClock probe timed out: '
                                       + json.dumps(state))

                def menu_button_state_when(predicate):
                    deadline = time.monotonic() + 8
                    state = None
                    while time.monotonic() < deadline:
                        result = ipc(config, 'menuButtonState')
                        if result.returncode == 0:
                            try:
                                state = json.loads(result.stdout)
                            except json.JSONDecodeError:
                                state = None
                            if state is not None and state.get('button') is not None \
                                    and predicate(state):
                                return state
                        if process.poll() is not None:
                            raise RuntimeError(log_path.read_text())
                        time.sleep(0.03)
                    raise RuntimeError(log_path.read_text() + '\nMenu button probe timed out: '
                                       + json.dumps(state))

                mounted = state_when(lambda state: state['enabled'] and state['count'] >= 1)
                assert mounted['servicesLoaded'], mounted
                remembered = ipc(config, 'rememberAirplane')
                assert remembered.returncode == 0 and remembered.stdout.strip() == 'true', remembered
                assert mounted['screenCount'] >= 1, mounted
                # One bar per allowed screen, anchored to the top edge.
                assert mounted['count'] == mounted['screenCount'], mounted
                for bar in mounted['bars']:
                    assert bar['visible'] is True, bar
                    assert bar['reserved'] > 0, bar
                    assert bar['exclusiveZone'] == bar['reserved'], bar
                    assert bar['width'] == bar['screenWidth'], bar
                    assert bar['height'] == bar['screenHeight'], bar
                    assert bar['screen'], bar

                # The live per-screen state is published to the menu controller.
                for bar in mounted['bars']:
                    assert bar['barShown'] is True, bar
                    assert bar['topBarVisible'] is True, bar
                    assert bar['topBarHeight'] == bar['reserved'], bar

                # Panel-owned screen selection follows the same screen rules
                # as the dock but must not change them. With two connected
                # outputs, selecting one leaves exactly one panel.
                if mounted['screenCount'] > 1:
                    assert ipc(config, 'selectFirstScreen').returncode == 0
                    selected = state_when(lambda state: state['count'] == 1)
                    assert selected['count'] == 1, selected
                    assert ipc(config, 'panelScreenMode', 'all').returncode == 0
                    state_when(lambda state: state['count'] == mounted['screenCount'])

                # Hiding the bar while the menu is mapped preserves its
                # exclusive reservation and publishes visible=false; opting the
                # bar above the menu publishes visible=true again.
                assert ipc(config, 'overMenu', 'false').returncode == 0
                assert ipc(config, 'mapMenu', 'true').returncode == 0
                hidden = state_when(lambda state: not state['bars'][0]['barShown'])
                first = hidden['bars'][0]
                assert first['visible'] is True, first
                assert first['exclusiveZone'] == first['reserved'], first
                assert first['topBarVisible'] is False, first
                assert ipc(config, 'overMenu', 'true').returncode == 0
                over = state_when(lambda state: state['bars'][0]['barShown'])
                first = over['bars'][0]
                assert first['topBarVisible'] is True, first
                assert first['topBarHeight'] == first['reserved'], first
                assert ipc(config, 'mapMenu', 'false').returncode == 0
                state_when(lambda state: state['bars'][0]['barShown'])

                assert ipc(config, 'mode', 'autohide').returncode == 0
                hidden = state_when(lambda state: all(not bar['barShown'] for bar in state['bars']))
                for bar in hidden['bars']:
                    assert bar['visible'] is True, bar
                    assert bar['exclusiveZone'] == 0, bar
                    assert bar['topBarVisible'] is False, bar
                assert ipc(config, 'mode', 'reserve').returncode == 0
                state_when(lambda state: all(bar['barShown'] and bar['exclusiveZone'] == bar['reserved']
                                             for bar in state['bars']))

                # Feed a deterministic desktop change into the real host while
                # preserving the user's active workspace on the compositor.
                assert ipc(config, 'openCalendar').stdout.strip() == 'true'
                state_when(lambda state: state['bars'][0]['popupOpen'] and state['memoryBusy'])
                assert ipc(config, 'selectDesktop', 'other').returncode == 0
                state_when(lambda state: state['count'] == 0 and not state['publishedScreens']
                           and state['servicesLoaded'] and not state['memoryBusy'])
                assert ipc(config, 'selectDesktop', 'work').returncode == 0
                state_when(lambda state: state['count'] == mounted['screenCount'] and all(
                    not bar['popupOpen'] and bar['topBarVisible'] and bar['exclusiveZone'] == bar['reserved']
                    for bar in state['bars']))

                # Control-centre size modes on the real layer surface. Auto is
                # the first-run profile; each explicit mode reports the popup
                # width and the whole popup must stay below the bar anchor and
                # inside the usable bottom edge. Custom applies its percentage
                # only to the 21-unit base width.
                assert ipc(config, 'openControls').returncode == 0
                opened = control_state_when(lambda c: c.get('available') and c.get('popup'))
                assert opened['popup']['width'] > 0, opened
                grid = opened['gridUnit']
                units = {'small': 17, 'medium': 21, 'large': 26, 'full': 21}

                def expected_width(unit, scale=100):
                    available = opened['popup']['availableRight'] - opened['popup']['availableLeft']
                    return min(unit * grid * scale / 100, available)

                assert opened['mode'] == 'auto' and not opened['custom'], opened
                assert opened['size']['resolvedMode'] in units, opened
                assert abs(opened['popup']['width']
                           - expected_width(units[opened['size']['resolvedMode']])) <= 1, opened
                print(f"Control centre auto: {opened['size']['resolvedMode']} "
                      f"{opened['popup']['width']}x{opened['popup']['height']} on "
                      f"{opened['bar']['screenWidth']}x{opened['bar']['screenHeight']}")
                for mode in ('small', 'medium', 'large', 'full'):
                    assert ipc(config, 'setControlCenter', mode, 'false', '100').returncode == 0
                    state = control_state_when(lambda c, mode=mode:
                        c.get('mode') == mode and c.get('popup'))
                    assert abs(state['popup']['width'] - expected_width(units[mode])) <= 1, state
                    assert state['size']['fillHeight'] == (mode == 'full'), state
                    assert state['size']['singleColumn'] == (mode == 'small'), state
                    if mode == 'full':
                        assert state['popup']['y'] >= state['popup']['anchorBottomY'] - 1, state
                        assert (state['popup']['y'] + state['popup']['height']
                                <= state['popup']['availableBottom'] + 1), state
                        assert abs(state['popup']['height']
                                   - (state['popup']['maximumContentHeight']
                                      + state['popup']['tailHeight']
                                      + state['popup']['inset'] * 2
                                      + state['headerHeight'])) <= 2, state
                    print(f"Control centre {mode}: {state['popup']['width']}x"
                          f"{state['popup']['height']} at y={state['popup']['y']} "
                          f"(anchor {state['popup']['anchorBottomY']}, "
                          f"bottom {state['popup']['availableBottom']})")
                assert ipc(config, 'setControlCenter', 'medium', 'false', '100').returncode == 0
                for scale in (75, 100, 150):
                    assert ipc(config, 'setControlCenter', 'medium', 'true', str(scale)).returncode == 0
                    state = control_state_when(lambda c, scale=scale:
                        c.get('custom') and c.get('scale') == scale and c.get('popup'))
                    assert abs(state['popup']['width'] - expected_width(21, scale)) <= 1, state
                    assert state['size']['fillHeight'] is False, state
                    print(f"Control centre custom {scale}%: {state['popup']['width']}x"
                          f"{state['popup']['height']}")
                assert ipc(config, 'setControlCenter', 'medium', 'false', '100').returncode == 0
                state = control_state_when(lambda c: c.get('mode') == 'medium' and not c.get('custom'))
                assert abs(state['popup']['width'] - expected_width(21)) <= 1, state
                assert ipc(config, 'closeControls').returncode == 0
                control_state_when(lambda c: not c.get('popup'))

                assert ipc(config, 'setMediaFixture', 'absent').returncode == 0
                assert ipc(config, 'setSections').returncode == 0
                assert ipc(config, 'openControls').returncode == 0
                sections = control_state_when(lambda c: c.get('popup')
                    and c.get('wifiVisible') is True and c.get('mediaVisible') is False)
                assert ipc(config, 'setMediaFixture', 'playing').returncode == 0
                sections_playing = control_state_when(lambda c: c.get('popup')
                    and c.get('wifiVisible') is True and c.get('mediaVisible') is True)
                assert sections_playing['mediaVisible'] is True, sections_playing
                print('Panel placement preserves centre functions on KWin')
                assert ipc(config, 'setMediaFixture', 'live').returncode == 0
                assert ipc(config, 'closeControls').returncode == 0
                control_state_when(lambda c: not c.get('popup'))
                assert ipc(config, 'resetSections').returncode == 0

                assert ipc(config, 'openVolumeEntry').returncode == 0
                entry = control_state_when(lambda c: c.get('popup')
                    and c.get('entryId') == 'volume' and c.get('anchorName') == 'panelIndicator-volume'
                    and c.get('audioMixerAvailable') is True)
                assert entry['popup']['width'] > 0, entry
                assert entry['entryContent']['width'] > 100, entry
                assert entry['entryContent']['height'] > 0, entry
                assert entry['entryContent']['controlWidth'] > 100, entry
                assert entry['entryContent']['controlHeight'] > 0, entry
                print('Per-entry balloon mounted at the panel volume indicator on KWin')
                assert ipc(config, 'closeControls').returncode == 0
                control_state_when(lambda c: not c.get('popup'))
                assert ipc(config, 'resetSections').returncode == 0

                assert ipc(config, 'setLayout', 'split').returncode == 0
                assert ipc(config, 'openControls').returncode == 0
                split = control_state_when(lambda c: c.get('popup')
                    and c.get('layout') == 'split' and c.get('split') is True)
                assert split['popup']['width'] > split['primaryWidth'], split
                assert split['popup']['x'] >= split['popup']['availableLeft'] - 1, split
                assert split['popup']['x'] + split['popup']['primaryWidth'] <= split['popup']['availableRight'] + 1, split
                print('Split control centre mounted inside KWin usable bounds')
                assert ipc(config, 'closeControls').returncode == 0
                control_state_when(lambda c: not c.get('popup'))
                assert ipc(config, 'setLayout', 'compact').returncode == 0

                # Native KWin activation is observed separately from the QtTest
                # client events. Physical compositor pointer routing stays manual.
                for design in ('compact', 'split'):
                    assert ipc(config, 'setLayout', design).returncode == 0
                    assert ipc(config, 'pin', 'true').returncode == 0
                    assert ipc(config, 'openControls').returncode == 0
                    control_state_when(lambda c: c.get('popup') and c.get('keepOpen'))
                    assert ipc(config, 'showInputTarget').returncode == 0
                    transferred = control_state_when(lambda c: c.get('inputTargetActive')
                                                     and c.get('popup'))
                    assert transferred['barActive'] is False, transferred
                    assert ipc(config, 'typeInInputTarget').returncode == 0
                    typed = control_state_when(lambda c: c.get('inputTargetText') == 'x')
                    assert typed['popup'] is not None, typed
                    assert ipc(config, 'pin', 'false').returncode == 0
                    control_state_when(lambda c: not c.get('popup'))
                    assert ipc(config, 'hideInputTarget').returncode == 0
                    print(f'Keep open {design}: KWin focus transfer and client input passed')
                assert ipc(config, 'setLayout', 'compact').returncode == 0

                # Clock formats drive the shared SystemClock precision and the
                # real bar text. Seconds need the Seconds precision; a hidden
                # date leaves only the time visible while the accessible name
                # keeps the full timestamp.
                assert ipc(config, 'setClock', '24h-seconds', 'named-long').returncode == 0
                clock = clock_state_when(lambda c: c['timeFormat'] == '24h-seconds'
                    and c['dateFormat'] == 'named-long')
                assert clock['secondsPrecision'] is True, clock
                assert clock['timeText'].count(':') == 2, clock
                assert clock['showDate'] is True, clock
                assert clock['text'] == clock['full'], clock
                assert len(clock['accessibleName']) > len(clock['timeOnly']), clock
                print(f"Clock seconds: {clock['text']} (precision {clock['precision']})")
                first_clock = clock
                time.sleep(1.1)
                clock_state_when(lambda c: c['timeText'] != first_clock['timeText'])
                assert ipc(config, 'setClock', '24h', 'hidden').returncode == 0
                clock = clock_state_when(lambda c: c['timeFormat'] == '24h'
                    and c['dateFormat'] == 'hidden')
                assert clock['secondsPrecision'] is False, clock
                assert clock['showDate'] is False, clock
                assert clock['text'] == clock['timeOnly'], clock
                assert len(clock['accessibleName']) > len(clock['timeOnly']), clock
                print(f"Clock time only: {clock['text']}")
                assert ipc(config, 'setClock', 'system', 'system').returncode == 0
                clock_state_when(lambda c: c['timeFormat'] == 'system'
                    and c['dateFormat'] == 'system')

                # Menu button customization applies live on the real bar: the
                # icon, the text switch, the Punchi fallback for blank text, and
                # the stored-but-unavailable icon preference.
                long_text = 'Punchi menu personalizado con un texto largo'
                assert ipc(config, 'setMenuButton', 'folder', 'true', long_text).returncode == 0
                menu = menu_button_state_when(lambda s: s['button']['text'] == long_text)
                assert menu['icon'] == 'folder' and menu['effectiveIcon'] == 'folder', menu
                assert menu['showText'] is True and menu['button']['showLabel'] is True, menu
                assert menu['button']['accessibleName'] == 'Punchi menu', menu
                assert menu['button']['width'] <= menu['maximumLabelWidth'] + 80, menu
                print(f"Menu button: icon={menu['icon']} text={menu['button']['text']!r} "
                      f"showLabel={menu['button']['showLabel']} width={menu['button']['width']}")
                assert ipc(config, 'setMenuButton', 'folder', 'false', long_text).returncode == 0
                menu = menu_button_state_when(lambda s: s['showText'] is False)
                assert menu['button']['showLabel'] is False, menu
                assert menu['button']['accessibleName'] == 'Punchi menu', menu
                assert menu['button']['iconName'] == 'folder', menu
                assert menu['button']['width'] <= 80, menu
                assert ipc(config, 'setMenuButton', 'start-here-kde', 'true', '   ').returncode == 0
                menu = menu_button_state_when(lambda s: s['label'] == 'Punchi')
                assert menu['button']['text'] == 'Punchi', menu
                assert ipc(config, 'setMenuButton', 'punchi-missing-menu-icon',
                           'true', '').returncode == 0
                menu = menu_button_state_when(
                    lambda s: s['icon'] == 'punchi-missing-menu-icon')
                assert menu['button']['iconName'] == 'punchi-missing-menu-icon', menu
                assert menu['button']['fallbackIconName'] == 'start-here-kde', menu
                assert ipc(config, 'setMenuButton', 'start-here-kde', 'true', '').returncode == 0

                # Disabling the switch releases the surface and its reservation.
                assert ipc(config, 'disable').returncode == 0
                released = state_when(lambda state: not state['enabled'] and state['count'] == 0
                                      and not state['servicesLoaded'] and state['airplaneRetained']
                                      and not state['memoryBusy'])
                assert released['count'] == 0, released
                assert process.poll() is None, log_path.read_text()

                # Re-enabling mounts exactly one surface again.
                assert ipc(config, 'enable').returncode == 0
                remounted = state_when(lambda state: state['enabled'] and state['count'] >= 1
                                       and state['servicesLoaded'] and state['airplaneRetained'])
                assert remounted['count'] == remounted['screenCount'], remounted
                print('Top panel mount, exclusive reservation and teardown on the real compositor: passed')
            finally:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
            leftover = subprocess.run(['pgrep', '-af', str(config)], capture_output=True, text=True)
            assert leftover.returncode != 0, leftover.stdout
        output = log_path.read_text()
        print(output, end='')
        assert not re.search(r'ReferenceError|TypeError|Binding loop|Failed to load|'
                             r'Unable to assign|at engine destruction', output), output
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
