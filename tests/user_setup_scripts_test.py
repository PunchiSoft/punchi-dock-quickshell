#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the user setup scripts' syntax, help and menu contract."""

from pathlib import Path
from typing import Optional
import os
import pty
import re
import select
import shlex
import signal
import shutil
import subprocess
import tempfile
import time


def run_script(root: Path, script: Path, *arguments: str,
               input_text: Optional[str] = None,
               locale: str = 'C.UTF-8') -> subprocess.CompletedProcess:
    with tempfile.TemporaryDirectory(prefix='punchi-setup-test-') as temporary:
        home = Path(temporary)
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'LC_ALL': locale,
        })
        return subprocess.run(
            ['bash', str(script), *arguments],
            cwd=root,
            env=environment,
            input=input_text,
            text=True,
            capture_output=True,
            check=False,
            timeout=30,
        )


def check_branch_menu(root: Path, setup: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-branch-menu-') as temporary:
        sandbox = Path(temporary)
        checkout = sandbox / 'checkout'
        linked = sandbox / 'linked worktree'
        checkout.mkdir()

        def git(*args: str, cwd: Path = checkout) -> str:
            return subprocess.check_output(['git', *args], cwd=cwd, text=True).strip()

        git('init', '--quiet', '-b', 'main')
        git('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
            'commit', '--quiet', '--allow-empty', '-m', 'Initial')
        git('switch', '--quiet', '-c', 'work/current')
        git('branch', 'work/linked')
        git('worktree', 'add', '--quiet', str(linked), 'work/linked')
        git('branch', 'work/new')
        (linked / 'local-change').touch()

        script = '''
            source "$1"
            punchi_project_root="$2"
            PUNCHI_BUILD_DIR="$2/explicit-build"
            show_header() { :; }
            punchi_action_install() { printf 'install:%s:%s\\n' "$punchi_project_root" "$PUNCHI_BUILD_DIR"; }
            punchi_action_build() { printf 'build:%s:%s\\n' "$punchi_project_root" "$PUNCHI_BUILD_DIR"; }
            punchi_action_try() {
                printf 'try:%s:%s:%s\\n' "$punchi_project_root" "$PUNCHI_BUILD_DIR" "${1:-current}"
                if [[ -f "$punchi_project_root/local-change" ]]; then printf 'local change\\n'; fi
            }
            PUNCHI_ASSUME_YES="$3" interactive_menu
        '''

        def menu(input_text: str, allow_creation: bool = True) -> str:
            result = subprocess.run(
                ['bash', '-c', script, 'branch-menu', str(setup), str(checkout),
                 str(int(allow_creation))], cwd=root,
                env=os.environ | {'LC_ALL': 'es_CL.UTF-8', 'NO_COLOR': '1'},
                input=input_text, capture_output=True, text=True, timeout=10)
            assert result.returncode == 0, result.stdout + result.stderr
            return result.stdout

        declined = menu('3\n2\n4\n10\n', allow_creation=False)
        assert 'try:' not in declined
        assert len(list(sandbox.iterdir())) == 2, list(sandbox.iterdir())
        output = menu('3\n2\n0\n1\n3\n2\n3\n3\n2\n4\n1\n2\n10\n')
        for line in ('[1] main', '[2] work/current', '[3] work/linked', '[4] work/new',
                     f'try:{checkout}:{checkout}/explicit-build:current',
                     f'try:{linked}::replace-installed', 'local change'):
            assert line in output, output
        main_tree = git('for-each-ref', '--format=%(worktreepath)', 'refs/heads/main')
        new_tree = git('for-each-ref', '--format=%(worktreepath)', 'refs/heads/work/new')
        assert main_tree and new_tree and main_tree != new_tree, output
        assert f'try:{new_tree}::replace-installed' in output, output
        assert f'install:{main_tree}:' in output and f'build:{main_tree}:' in output, output
        assert git('branch', '--show-current') == 'work/current'
        assert (linked / 'local-change').is_file()
        git('branch', 'work/newer')
        assert '[5] work/newer' in menu('3\n2\n0\n0\n10\n')


def check_branch_trial_restart(root: Path, setup: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-branch-restart-') as temporary:
        script = '''
            source "$1"
            trial_path="$2/trial-profile"
            installed_path="$2/installed"
            installed_running=1
            punchi_source_checkout_available() { :; }
            punchi_require_kde_environment() { :; }
            punchi_phase_dependencies() { :; }
            punchi_phase_build() { printf 'built\\n'; }
            punchi_install_root() { printf '%s\\n' "$installed_path"; }
            punchi_trial_profile_dir() { printf '%s\\n' "$trial_path"; }
            punchi_wait_for_dock_lock() { printf 'lock released\\n'; }
            punchi_running_path() { [[ "$1" == */installed && "$installed_running" == 1 ]]; }
            punchi_restore_path() { installed_running=0; printf 'stopped\\n'; }
            punchi_run_dock() {
                [[ "$PUNCHI_PROFILE_DIR" == "$trial_path" && "$installed_running" == 0 ]] || return 1
                printf 'trial\\n'
                return 130
            }
            punchi_trial_cleanup() { rmdir -- "$1" && printf 'cleaned\\n'; }
            punchi_restart_installed() { printf 'restarted\\n'; }
            PUNCHI_ASSUME_YES=1 punchi_action_try replace-installed
        '''
        result = subprocess.run(
            ['bash', '-c', script, 'branch-restart', str(setup), temporary],
            cwd=root, env=os.environ | {'LC_ALL': 'C.UTF-8'}, capture_output=True,
            text=True, timeout=10)
        assert result.returncode == 130, result.stdout + result.stderr
        events = {'built', 'stopped', 'lock released', 'trial', 'cleaned', 'restarted'}
        assert [line for line in result.stdout.splitlines() if line in events] == [
            'built', 'stopped', 'lock released', 'trial', 'lock released',
            'cleaned', 'restarted'], result.stdout
        assert not list(Path(temporary).iterdir())


def check_single_instance_guard(root: Path, start: Path) -> None:
    flock = shutil.which('flock')
    if not flock:
        return

    with tempfile.TemporaryDirectory(prefix='punchi-instance-test-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text(
            '#!/usr/bin/env bash\n'
            'if [[ "${1:-}" == "list" ]]; then\n'
            '    if [[ "${3:-}" == "/tmp/punchi-other" ]]; then\n'
            '        printf \'%s\\n\' \'[{"id":"other"}]\'\n'
            '    else\n'
            '        printf \'%s\\n\' \'[]\'\n'
            '    fi\n'
            '    exit 0\n'
            'fi\n'
            'exit 0\n')
        fake_qs.chmod(0o755)

        runtime = home / 'runtime'
        runtime.mkdir()
        lock_dir = runtime / f'punchi-dock-quickshell-{os.getuid()}'
        lock_dir.mkdir()
        instance_path = lock_dir / 'instance.path'
        instance_path.write_text('/tmp/punchi-other\n')

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_RUNTIME_DIR': str(runtime),
            'PUNCHI_ALLOW_NON_KDE': '1',
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })

        holder = subprocess.Popen([
            'bash', '-c',
            f'exec 9>"{lock_dir / "instance.lock"}"; {flock} -n 9; exec sleep 10',
        ])
        try:
            time.sleep(0.2)
            blocked = subprocess.run(
                ['bash', str(start)], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=10)
            combined = blocked.stdout + blocked.stderr
            assert blocked.returncode != 0
            assert 'already running from' in combined
            assert '/tmp/punchi-other' in combined
        finally:
            holder.terminate()
            try:
                holder.wait(timeout=3)
            except subprocess.TimeoutExpired:
                holder.kill()
                holder.wait()

        instance_path.unlink()
        applications = home / 'data' / 'applications'
        applications.mkdir(parents=True)
        for exec_path in (
            '/tmp/punchi-other/build/punchi-window-state',
            '/tmp/punchi-other/build/build-fedora/punchi-window-state',
            '/tmp/punchi-other/build/dev/punchi-window-state',
        ):
            (applications / 'org.punchi.Shell.WindowState.desktop').write_text(
                '[Desktop Entry]\n'
                'Type=Application\n'
                'Name=Punchi Dock Quickshell Window State\n'
                'NoDisplay=true\n'
                'Terminal=false\n'
                f'Exec="{exec_path}"\n'
                'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management\n')
            detected = subprocess.run(
                ['bash', str(start)], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=10)
            combined = detected.stdout + detected.stderr
            assert detected.returncode != 0, exec_path
            assert 'already running from' in combined, (exec_path, combined)
            assert '/tmp/punchi-other' in combined, (exec_path, combined)


def check_instance_lock_error(root: Path, start: Path) -> None:
    """A broken lock helper must not be reported as a running instance."""
    with tempfile.TemporaryDirectory(prefix='punchi-lock-error-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        for name, body in {
            'qs': '#!/bin/sh\nprintf "[]\\n"\n',
            'flock': '#!/bin/sh\necho "fixture lock failure" >&2\nexit 42\n',
        }.items():
            command = fake_bin / name
            command.write_text(body)
            command.chmod(0o755)
        runtime = home / 'runtime'
        runtime.mkdir()
        env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home / 'data'),
                   XDG_STATE_HOME=str(home / 'state'), XDG_CONFIG_HOME=str(home / 'config'),
                   PUNCHI_RUNTIME_DIR=str(runtime), PUNCHI_ALLOW_NON_KDE='1',
                   PATH=str(fake_bin) + os.pathsep + os.environ.get('PATH', ''))
        result = subprocess.run(['bash', str(start)], cwd=root, env=env,
                                capture_output=True, text=True, timeout=8)
        assert result.returncode != 0
        assert 'fixture lock failure' in result.stderr, result.stderr
        assert 'startup lock failed (exit 42)' in result.stderr, result.stderr
        assert 'already starting' not in result.stderr, result.stderr
        assert 'already running' not in result.stderr, result.stderr
        assert not list(runtime.rglob('.instance-lock-ready.*'))


def check_instance_lock_lifecycle(root: Path, start: Path) -> None:
    """The lock follows the dock, not a long-lived child launched by it."""
    flock = shutil.which('flock')
    if not flock:
        return

    with tempfile.TemporaryDirectory(prefix='punchi-lock-lifecycle-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        build = home / 'build'
        (build / 'qml/Punchi/Kde').mkdir(parents=True)
        (build / 'qml/Punchi/Kde/libpunchikdeplugin.so').write_text('')
        (build / 'libpunchikde.so').write_text('')
        (build / 'qml/Punchi/Kde/libpunchikde.so').write_text('')
        backend = build / 'punchi-window-state'
        backend.write_text('#!/usr/bin/env bash\nexit 0\n')
        backend.chmod(0o755)

        # flock must execute the Bash holder independently of the login shell.
        login_shell = fake_bin / 'login-shell'
        login_shell.write_text('#!/bin/sh\nexit 42\n')
        login_shell.chmod(0o755)

        child_file = home / 'child.pid'
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text(
            '#!/usr/bin/env bash\n'
            'if [[ "${1:-}" == "list" ]]; then printf "[]\\n"; exit 0; fi\n'
            'if [[ "${1:-}" == "--path" ]]; then\n'
            '    trap "exit 0" TERM INT\n'
            '    sleep 30 &\n'
            '    printf "%s\\n" "$!" > "${PUNCHI_TEST_CHILD_PID:?}"\n'
            '    wait\n'
            '    exit 0\n'
            'fi\n'
            'exit 0\n')
        fake_qs.chmod(0o755)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_RUNTIME_DIR': str(home / 'runtime'),
            'PUNCHI_BUILD_DIR': str(build),
            'PUNCHI_ALLOW_NON_KDE': '1',
            'PUNCHI_TEST_CHILD_PID': str(child_file),
            'SHELL': str(login_shell),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        (home / 'runtime').mkdir()
        children = []
        processes = []

        def wait_for_child(timeout: float = 6) -> int:
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                if child_file.exists():
                    text = child_file.read_text().strip()
                    if text:
                        return int(text)
                time.sleep(0.02)
            raise AssertionError('fake Quickshell child was not started')

        def start_process() -> subprocess.Popen:
            process = subprocess.Popen(
                ['bash', str(start)], cwd=root, env=environment,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                text=True, start_new_session=True)
            processes.append(process)
            return process

        def stop(process: subprocess.Popen) -> None:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()

        first = start_process()
        try:
            first_child = wait_for_child()
            children.append(first_child)
            time.sleep(0.3)
            blocked = subprocess.run(
                ['bash', str(start)], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=10)
            assert blocked.returncode != 0, blocked.stdout + blocked.stderr
            assert 'already running' in (blocked.stdout + blocked.stderr)

            stop(first)
            # The child launched by the dock must survive the dock shutdown.
            os.kill(first_child, 0)
            lock_file = home / 'runtime' / f'punchi-dock-quickshell-{os.getuid()}' / 'instance.lock'
            deadline = time.monotonic() + 6
            while time.monotonic() < deadline and subprocess.run(
                    [flock, '-n', str(lock_file), '-c', 'true'],
                    capture_output=True, check=False).returncode != 0:
                time.sleep(0.05)
            assert subprocess.run([flock, '-n', str(lock_file), '-c', 'true'],
                                  capture_output=True, check=False).returncode == 0,                 'the instance lock remained held by the surviving child'

            child_file.unlink(missing_ok=True)
            third = start_process()
            third_child = wait_for_child()
            children.append(third_child)
            assert third_child != first_child
            blocked_again = subprocess.run(
                ['bash', str(start)], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=10)
            assert blocked_again.returncode != 0
            assert 'already running' in (blocked_again.stdout + blocked_again.stderr)
            stop(third)
        finally:
            for process in processes:
                stop(process)
            for pid in children:
                try:
                    os.kill(pid, signal.SIGTERM)
                except ProcessLookupError:
                    pass
                except PermissionError:
                    pass
            deadline = time.monotonic() + 2
            while time.monotonic() < deadline:
                alive = False
                for pid in children:
                    try:
                        os.kill(pid, 0)
                        alive = True
                    except ProcessLookupError:
                        pass
                if not alive:
                    break
                time.sleep(0.02)
            for pid in children:
                try:
                    os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass


def check_dependency_maps(root: Path) -> None:
    common = root / 'scripts-user/lib/setup-common.sh'
    library = root / 'scripts-user/lib/setup-deps.sh'
    result = subprocess.run(
        ['bash', '-c',
         f'source "{common}"; source "{library}"; '
         'punchi_package_group debian runtime; echo ---; '
         'punchi_package_group debian build; echo ---; '
         'punchi_package_group arch build; echo ---; '
         'punchi_distro_family ubuntu debian'],
        cwd=root, capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stderr
    debian, debian_build, arch, family = result.stdout.split('---')
    assert 'quickshell' in debian
    assert 'qml6-module-org-kde-kirigami' in debian
    assert 'qml6-module-org-kde-desktop' in debian
    assert 'libkf6service-bin' in debian
    assert 'libplasmaactivitiesstats1' in debian
    assert 'libplasmaactivities-dev' in debian_build
    assert 'libplasmaactivitiesstats-dev' in debian_build
    assert not re.search(r'^libplasmaactivities[0-9]+$', debian + debian_build, re.M)
    # pkg-config is the build command no other Debian package in the list
    # depends on, so it has to be named: a live image ships it, a minimal
    # install does not.
    assert 'pkg-config' in debian_build
    assert 'qt6-base' in arch
    assert 'extra-cmake-modules' in arch
    assert family.strip() == 'debian'


def check_build_tree_layout(root: Path) -> None:
    """The build trees stay grouped under build/ and older layouts still resolve."""
    library = root / 'scripts-user/lib/build-dir.sh'

    def resolve(checkout: Path, distro: str, expression: str,
                override: str = '') -> str:
        os_release = checkout / 'os-release'
        os_release.write_text(f'ID={distro}\n')
        environment = f'PUNCHI_OS_RELEASE_FILE={shlex.quote(str(os_release))}; '
        if override:
            environment += f'PUNCHI_BUILD_DIR={shlex.quote(override)}; '
        result = subprocess.run(
            ['bash', '-c',
             f'punchi_project_root={shlex.quote(str(checkout))}; '
             f'{environment}'
             f'source {shlex.quote(str(library))}; {expression}'],
            capture_output=True, text=True, check=False)
        assert result.returncode == 0, result.stderr
        return result.stdout.strip()

    def make_tree(directory: Path) -> None:
        (directory / 'qml/Punchi/Kde').mkdir(parents=True)
        (directory / 'qml/Punchi/Kde/libpunchikdeplugin.so').write_text('')
        (directory / 'libpunchikde.so').write_text('')
        backend = directory / 'punchi-window-state'
        backend.write_text('')
        backend.chmod(0o755)

    with tempfile.TemporaryDirectory(prefix='punchi-build-layout-test-') as temporary:
        checkout = Path(temporary) / 'checkout'
        checkout.mkdir()
        grouped = checkout / 'build/build-debian'
        assert resolve(checkout, 'debian', 'punchi_build_dir') == str(grouped)
        assert resolve(checkout, 'fedora', 'punchi_build_dir') == \
            str(checkout / 'build/build-fedora'), 'Each distribution keeps its own tree'
        assert resolve(checkout, 'debian', 'punchi_build_dir_existing || echo') == \
            '', 'An empty checkout resolves no complete tree'

        flat = checkout / 'build-debian'
        make_tree(flat)
        assert resolve(checkout, 'debian', 'punchi_build_dir_existing') == str(flat), \
            'The flat build-<ID> tree stays readable'

        preset = checkout / 'build/dev'
        make_tree(preset)
        assert resolve(checkout, 'debian', 'punchi_build_dir_existing') == str(preset), \
            'The generic build/dev tree is preferred over the flat tree'

        make_tree(grouped)
        assert resolve(checkout, 'debian', 'punchi_build_dir_existing') == str(grouped), \
            'The distribution tree is preferred once it holds artifacts'

        override = Path(temporary) / 'custom'
        make_tree(override)
        assert resolve(checkout, 'debian', 'punchi_build_dir', str(override)) == \
            str(override), 'PUNCHI_BUILD_DIR overrides the location'
        assert resolve(checkout, 'debian', 'punchi_build_dir_existing', str(override)) == \
            str(override), 'The override is the first complete tree'


def check_debian_activities(root: Path) -> None:
    """Only the detailed report inspects the ABI. APT owns the install list."""
    probe = r'''
set -euo pipefail
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-deps.sh
punchi_report_command_group() { :; }
punchi_report_python_modules() { :; }
punchi_report_qml_modules() { :; }
punchi_kde_session_detected() { return 0; }
punchi_progress_update() { :; }
punchi_dependency_report debian "$1" || printf 'STATUS=%s\n' "$?"
printf '%s\n' '---'
punchi_missing_packages runtime debian
punchi_missing_packages build debian
'''
    with tempfile.TemporaryDirectory(prefix='punchi-activities-') as temporary:
        tools = Path(temporary)
        apt = tools / 'apt-cache'
        apt.write_text(r'''#!/bin/bash
echo apt >> "$CALLS"
[[ "$LC_ALL" == C && "$*" == "--no-all-versions show libplasmaactivities-dev" ]] || exit 2
printf '%s\n' "$CANDIDATE"
exit "$APT_STATUS"
''')
        dpkg = tools / 'dpkg-query'
        dpkg.write_text(r'''#!/bin/bash
case "${!#}" in
    libplasmaactivities-dev)
        [[ -n "$INSTALLED" ]] || exit 1
        if [[ "$2" == *Depends* ]]; then
            printf 'Depends: %s\n' "$INSTALLED"
            exit 0
        fi ;;
    libplasmaactivitiesstats1|libplasmaactivitiesstats-dev) [[ -n "$INSTALLED" ]] || exit 1 ;;
esac
printf 'install ok installed'
''')
        for tool in (apt, dpkg):
            tool.chmod(0o755)
        calls = tools / 'calls'

        def run(candidate='', installed='', status=0, detail=1):
            calls.write_text('')
            env = dict(os.environ, PATH=f'{tools}:{os.environ["PATH"]}',
                       TERM='dumb', NO_COLOR='1', CALLS=str(calls),
                       CANDIDATE=candidate, INSTALLED=installed, APT_STATUS=str(status))
            result = subprocess.run(['bash', '-c', probe, 'probe', str(detail)],
                                    cwd=root, env=env, capture_output=True,
                                    text=True, check=True, timeout=10)
            report, missing = result.stdout.split('---\n')
            assert ('STATUS=1' in report) == (not installed), report
            assert calls.read_text() == ('apt\n' if detail and not installed else '')
            expected = set() if installed else {
                'libplasmaactivities-dev', 'libplasmaactivitiesstats1',
                'libplasmaactivitiesstats-dev',
            }
            assert set(missing.split()) == expected, missing
            return report

        for abi in ('6', '7', '10'):
            name = 'libplasmaactivities' + abi
            report = run(f'Depends: libboost-dev, {name} (= 6.7.4-1), qt6-base-dev')
            assert name in report, report
        newer = 'Depends: libplasmaactivities7'
        assert 'libplasmaactivities6' in run(newer, installed='libplasmaactivities6 (= 6.3.4-1)')
        assert 'not detected' in run(newer, installed='qt6-base-dev')
        assert 'PlasmaActivities' not in run(newer, detail=0)
        for record in ('', 'Recommends: libplasmaactivities7',
                       'Depends: libplasmaactivities7-doc',
                       'Depends: libplasmaactivities6 | libplasmaactivities7',
                       'Depends: libplasmaactivities6, libplasmaactivities7',
                       'Depends: libplasmaactivities7; echo invalid'):
            assert 'not detected' in run(record)
        assert 'not detected' in run(newer, status=100)


def check_debian_backports_offer(root: Path) -> None:
    """Quickshell without an apt candidate is installed from backports first."""
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
punchi_distro_id() { printf '%s\n' debian; }
punchi_os_release_value() {
    [[ "${1:-}" == VERSION_CODENAME ]] && printf '%s\n' trixie
}
punchi_missing_packages() {
    case "$1" in
        runtime) printf '%s\n' quickshell ;;
        build)
            if [[ "${PUNCHI_TEST_EXTRA_PACKAGE:-}" == 1 ]]; then
                printf '%s\n' cmake
            fi
            ;;
        validation)
            if [[ "${PUNCHI_TEST_OPTIONAL_PACKAGE:-}" == 1 ]]; then
                printf '%s\n' python-dbus
            fi
            ;;
    esac
}
punchi_apt_config_dir() { printf '%s\n' "${PUNCHI_TEST_APT_DIR:?}"; }
punchi_confirm() {
    printf '%s\n' "$1" >> "${PUNCHI_TEST_PROMPT_LOG:?}"
    case "$1" in
        Add\ *) return "${PUNCHI_TEST_ACCEPT_BACKPORTS:-0}" ;;
        *) return 0 ;;
    esac
}
punchi_offer_dependency_install debian 1
'''

    with tempfile.TemporaryDirectory(prefix='punchi-backports-test-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        apt_log = home / 'apt.log'
        prompt_log = home / 'prompts.log'
        prompt_log.write_text('')
        apt_config = home / 'apt'
        (apt_config / 'sources.list.d').mkdir(parents=True)

        (fake_bin / 'apt-cache').write_text(
            '#!/usr/bin/env bash\n'
            'if [[ "${1:-}" == "policy" ]]; then\n'
            '    printf "%s:\\n  Candidate: %s\\n" "${2:-}" '
            '"${PUNCHI_TEST_CANDIDATE:-(none)}"\n'
            'fi\n')
        (fake_bin / 'apt-get').write_text(
            '#!/usr/bin/env bash\n'
            f'printf "%s\\n" "$*" >> "{apt_log}"\n')
        (fake_bin / 'sudo').write_text(
            '#!/usr/bin/env bash\n'
            'exec "$@"\n')
        for command in (fake_bin / 'apt-cache', fake_bin / 'apt-get',
                        fake_bin / 'sudo'):
            command.chmod(0o755)

        def run(extra: Optional[dict] = None) -> subprocess.CompletedProcess:
            environment = os.environ.copy()
            environment.update({
                'TERM': 'dumb',
                'NO_COLOR': '1',
                'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
                'PUNCHI_TEST_APT_DIR': str(apt_config),
                'PUNCHI_TEST_PROMPT_LOG': str(prompt_log),
            })
            if extra:
                environment.update(extra)
            return subprocess.run(
                [shutil.which('bash') or 'bash', '-c', probe],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)

        accepted = run({'PUNCHI_TEST_ACCEPT_BACKPORTS': '0'})
        assert accepted.returncode == 0, accepted.stdout + accepted.stderr
        sources = apt_config / 'sources.list.d' / 'debian-backports.list'
        assert sources.read_text().strip() == (
            'deb http://deb.debian.org/debian trixie-backports main')
        log = apt_log.read_text()
        assert 'update' in log, log
        assert 'install -y -t trixie-backports quickshell' in log, log
        assert 'Quickshell was installed from trixie-backports.' in accepted.stdout
        assert 'Missing dependencies (1)' in accepted.stdout, accepted.stdout
        assert 'Required repository' in accepted.stdout, accepted.stdout
        assert 'Repository added: trixie-backports' in accepted.stdout, accepted.stdout
        prompts = prompt_log.read_text().splitlines()
        assert prompts == [
            'Add trixie-backports? [y/N]: ',
            'Install the 1 missing package now? [y/N]: ',
        ], prompts
        apt_log.write_text('')
        prompt_log.write_text('')
        sources.unlink()

        declined = run({
            'PUNCHI_TEST_ACCEPT_BACKPORTS': '1',
            'PUNCHI_TEST_EXTRA_PACKAGE': '1',
        })
        assert declined.returncode == 0, declined.stdout + declined.stderr
        assert not sources.exists()
        log = apt_log.read_text()
        assert 'install -y cmake' in log, log
        assert 'quickshell' not in log, log
        assert 'Quickshell remains missing.' in declined.stdout
        assert 'sudo apt-get install -y -t trixie-backports quickshell' \
            in declined.stdout
        # The repository question and the install question stay separate, and a
        # declined repository keeps quickshell out of the batched apt call.
        assert 'Repository added' not in declined.stdout, declined.stdout
        prompts = prompt_log.read_text().splitlines()
        assert prompts == [
            'Add trixie-backports? [y/N]: ',
            'Install the 1 missing package now? [y/N]: ',
        ], prompts
        prompt_log.write_text('')

        # The validation group is optional for running the dock, yet it is
        # part of the batch: a fresh Arch system kept a red check because the
        # assistant listed python-dbus as missing and never offered it.
        apt_log.write_text('')
        prompt_log.write_text('')
        sources.unlink(missing_ok=True)
        optional = run({
            'PUNCHI_TEST_CANDIDATE': '6.13.0-1',
            'PUNCHI_TEST_OPTIONAL_PACKAGE': '1',
        })
        assert optional.returncode == 0, optional.stdout + optional.stderr
        assert 'Optional' in optional.stdout, optional.stdout
        assert 'python-dbus' in optional.stdout, optional.stdout
        assert 'install -y quickshell python-dbus' in apt_log.read_text(), \
            apt_log.read_text()

        apt_log.write_text('')
        available = run({'PUNCHI_TEST_CANDIDATE': '6.13.0-1'})
        assert available.returncode == 0, available.stdout + available.stderr
        assert not sources.exists()
        log = apt_log.read_text()
        assert 'install -y quickshell' in log, log
        assert '-t trixie-backports' not in log, log


def check_install_failure_clock_hint(root: Path) -> None:
    """A signature that is not valid yet is reported as a clock problem."""
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
punchi_run_install_step bash -c 'printf "%s\n" "${PUNCHI_TEST_APT_MESSAGE:?}" >&2; exit 100'
'''

    def run(message: str) -> subprocess.CompletedProcess:
        environment = os.environ.copy()
        environment.update({
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'PUNCHI_TEST_APT_MESSAGE': message,
        })
        return subprocess.run(
            [shutil.which('bash') or 'bash', '-c', probe],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)

    ahead = run('W: signature verification failed: Not live until '
                '2999-01-01T00:00:00Z')
    assert ahead.returncode != 0
    assert 'the system clock is behind' in ahead.stdout, ahead.stdout
    assert '2999-01-01T00:00:00Z' in ahead.stdout, ahead.stdout
    assert 'timedatectl set-local-rtc 1' in ahead.stdout, ahead.stdout

    behind = run('W: signature verification failed: Not live until '
                 '2000-01-01T00:00:00Z')
    assert behind.returncode != 0
    assert 'the system clock is behind' not in behind.stdout, behind.stdout

    unrelated = run('E: Unable to locate package quickshell')
    assert unrelated.returncode != 0
    assert 'clock' not in unrelated.stdout, unrelated.stdout


def check_dependency_report_layout(root: Path) -> None:
    """The phase report stays compact; the detailed view keeps every item."""
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-progress.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
# setup.sh installs this teardown for the entry point; the probe calls the
# dependency check directly, so it installs the same trap and proves it runs.
trap punchi_setup_cleanup EXIT
# The report picks its package manager with command -v; this probe runs on
# hosts without rpm.
rpm() { return 0; }
punchi_distro_family() { printf '%s\n' fedora; }
punchi_distro_id() { printf '%s\n' fedora; }
punchi_distro_like() { :; }
punchi_system_name() { printf '%s\n' 'Test Linux'; }
punchi_git_install_hint() { printf '%s\n' 'dnf install git'; }
punchi_command_group() {
    case "$1" in
        runtime) printf '%s\n' bash sh ;;
        build)
            if [[ -n "${LAYOUT_MISSING_COMMAND:-}" ]]; then
                printf '%s\n' grep missing-command-xyz
            else
                printf '%s\n' grep sed
            fi
            ;;
        validation) printf '%s\n' head ;;
    esac
}
punchi_package_group() {
    case "$2" in
        runtime) printf '%s\n' pkg-one pkg-two ;;
        build) printf '%s\n' pkg-three ;;
        validation) printf '%s\n' pkg-four ;;
    esac
}
punchi_package_installed() { [[ "${1:-}" != pkg-three ]]; }
punchi_kde_session_detected() { return 0; }
punchi_dependency_check 0 "$1"
printf 'STATUS=%s\n' "$?"
'''

    def run(detail: str, columns: str = '100',
            extra: Optional[dict] = None) -> subprocess.CompletedProcess:
        environment = os.environ.copy()
        environment.update({
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'COLUMNS': columns,
        })
        if extra:
            environment.update(extra)
        with tempfile.TemporaryDirectory(prefix='punchi-deps-layout-') as temporary:
            environment['TMPDIR'] = temporary
            result = subprocess.run(
                [shutil.which('bash') or 'bash', '-c', probe, 'layout', detail],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)
            leftovers = sorted(path.name for path in Path(temporary).iterdir())
            assert not leftovers, \
                'the dependency report left temporary files: ' + ', '.join(leftovers)
            return result

    compact = run('0')
    assert compact.returncode == 0, compact.stdout + compact.stderr
    compact_lines = compact.stdout.splitlines()
    assert 'Runtime commands' in compact.stdout, compact.stdout
    assert '2/2 ready' in compact.stdout, compact.stdout
    assert 'Fedora packages' in compact.stdout, compact.stdout
    assert 'runtime 2/2, build 0/1, validation 1/1' in compact.stdout, compact.stdout
    assert '[missing] pkg-three' in compact.stdout, compact.stdout
    assert '[ok] bash' not in compact.stdout, \
        'The compact report expanded installed items'
    assert 'STATUS=1' in compact.stdout, compact.stdout
    assert 'Dependency check' not in compact.stdout, \
        'The phase summary repeated the phase title:\n' + compact.stdout
    assert 'Distribution:' not in compact.stdout, \
        'The phase summary repeated the distribution line:\n' + compact.stdout
    assert not any(line and set(line) == {'-'} for line in compact_lines), \
        'The phase summary printed rules:\n' + compact.stdout
    body = [line for line in compact_lines if not line.startswith('STATUS=')]
    assert len(body) <= 9, 'The compact report is not compact:\n' + compact.stdout

    missing_command = run('0', extra={'LAYOUT_MISSING_COMMAND': '1'})
    assert '1/2 ready' in missing_command.stdout, missing_command.stdout
    assert '[missing] missing-command-xyz' in missing_command.stdout, \
        missing_command.stdout

    detailed = run('1')
    assert detailed.returncode == 0, detailed.stdout + detailed.stderr
    detail_lines = detailed.stdout.splitlines()
    assert 'Dependency check' in detailed.stdout, detailed.stdout
    assert 'Distribution: Test Linux (fedora)' in detailed.stdout, detailed.stdout
    assert '[missing] pkg-three' in detailed.stdout, detailed.stdout
    assert any('[ok] bash' in line and '[ok] sh' in line for line in detail_lines), \
        'The detailed report did not use columns'
    assert any('[ok] pkg-one' in line and '[ok] pkg-two' in line
               for line in detail_lines), detailed.stdout
    assert 'STATUS=1' in detailed.stdout, detailed.stdout

    narrow = run('1', columns='40')
    assert narrow.returncode == 0, narrow.stdout + narrow.stderr
    assert any('[ok] bash' in line and '[ok] sh' not in line
               for line in narrow.stdout.splitlines()), \
        'A narrow terminal must fall back to one item per line'

    measured = run('1', columns='100', extra={'PUNCHI_UI_COLUMNS': '40'})
    assert measured.returncode == 0, measured.stdout + measured.stderr
    assert any('[ok] bash' in line and '[ok] sh' not in line
               for line in measured.stdout.splitlines()), \
        'The width measured by the progress runner must win over COLUMNS'


def check_unsupported_distribution_notice(root: Path) -> None:
    """A distribution without a package map is told who installs the packages.

    The offer is skipped for such a family, so the report is the only place that
    can name the next step. openSUSE reached this branch with missing runtime
    packages and no install option at all.
    """
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-progress.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
trap punchi_setup_cleanup EXIT
punchi_distro_family() { printf '%s\n' "$PROBE_FAMILY"; }
punchi_distro_id() { printf '%s\n' opensuse-tumbleweed; }
punchi_distro_like() { :; }
punchi_system_name() { printf '%s\n' 'Test Linux'; }
punchi_git_install_hint() { printf '%s\n' 'zypper install git'; }
punchi_command_group() {
    case "$1" in
        runtime) printf '%s\n' bash sh ;;
        build) printf '%s\n' cmake grep ;;
        validation) printf '%s\n' head ;;
    esac
}
punchi_kde_session_detected() { return 0; }
punchi_dependency_check 0 "$1"
printf 'STATUS=%s\n' "$?"
'''

    def run(family: str) -> subprocess.CompletedProcess:
        environment = os.environ.copy()
        environment.update({
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'COLUMNS': '100',
            'PROBE_FAMILY': family,
        })
        with tempfile.TemporaryDirectory(prefix='punchi-deps-notice-') as temporary:
            environment['TMPDIR'] = temporary
            result = subprocess.run(
                [shutil.which('bash') or 'bash', '-c', probe, 'notice', '0'],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)
            leftovers = sorted(path.name for path in Path(temporary).iterdir())
            assert not leftovers, \
                'the dependency report left temporary files: ' + ', '.join(leftovers)
            return result

    unsupported = run('unsupported')
    assert unsupported.returncode == 0, unsupported.stdout + unsupported.stderr
    for line in (
        'This assistant installs packages on Fedora, Debian/Ubuntu and Arch',
        'only. On another distribution, install the equivalents above by',
        'hand. Where Quickshell is not packaged, quickshell.org lists how to',
        'obtain it; this project does not validate that path.',
    ):
        assert line in unsupported.stdout, \
            f'Missing notice line {line!r}:\n' + unsupported.stdout

    mapped = run('fedora')
    assert mapped.returncode == 0, mapped.stdout + mapped.stderr
    assert 'quickshell.org' not in mapped.stdout, \
        'A mapped distribution has an install offer and needs no notice:\n' \
        + mapped.stdout


def check_failure_log(root: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-log-test-') as temporary:
        home = Path(temporary)
        transcript = home / 'build.log'
        transcript.write_text('compiler output for the failure\n')
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_INSTALL_PREFIX': str(home / 'install'),
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            ['bash', '-c',
             f'set -euo pipefail; punchi_project_root="{root}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-deps.sh"; '
             f'punchi_write_failure_log build "{transcript}"'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        logs = list((home / 'Documents').glob('punchi-dock-quickshell-setup-*.log'))
        assert len(logs) == 1, logs
        content = logs[0].read_text()
        assert 'Punchi Dock Quickshell setup failure' in content
        assert 'Action: build' in content
        assert 'compiler output for the failure' in content


def check_restore_active_instance(root: Path, restore: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-restore-test-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        qs_log = home / 'qs.log'
        backend_log = home / 'backend.log'
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text(
            '#!/usr/bin/env bash\n'
            f'printf "%s\\n" "$*" >> "{qs_log}"\n'
            'if [[ "${1:-}" == "list" ]]; then\n'
            f'    if [[ "${{3:-}}" == "{home / "active"}" ]]; then\n'
            f'        if [[ -f "{home / "killed"}" ]]; then echo "[]"; else echo \'[{{"id":"active"}}]\'; fi\n'
            '    else\n'
            '        echo "[]"\n'
            '    fi\n'
            '    exit 0\n'
            'fi\n'
            'if [[ "${1:-}" == "kill" ]]; then\n'
            f'    touch "{home / "killed"}"\n'
            '    exit 0\n'
            'fi\n'
            'exit 0\n')
        fake_qs.chmod(0o755)

        active = home / 'active'
        (active / 'scripts-user').mkdir(parents=True)
        (active / 'build').mkdir()
        (active / 'shell.qml').write_text('import "modules/dock"\n')
        (active / 'scripts-user/restore-kde.sh').write_text('#!/usr/bin/env bash\n')
        backend = active / 'build/punchi-window-state'
        backend.write_text(
            '#!/usr/bin/env bash\n'
            f'printf "%s\\n" "$*" >> "{backend_log}"\n')
        backend.chmod(0o755)

        runtime = home / 'runtime'
        lock_dir = runtime / f'punchi-dock-quickshell-{os.getuid()}'
        lock_dir.mkdir(parents=True)
        (lock_dir / 'instance.path').write_text(str(active) + '\n')

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_STATE_HOME': str(home / 'state'),
            'XDG_RUNTIME_DIR': str(runtime),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            ['bash', str(restore)], cwd=root, env=environment,
            capture_output=True, text=True, check=False, timeout=20)
        assert result.returncode == 0, result.stdout + result.stderr
        qs_content = qs_log.read_text()
        assert f'kill --path {active}' in qs_content
        assert '--restore-desktop-settings' in backend_log.read_text()
        assert f'kill --path {root}' not in qs_content


def check_restore_and_quoting_hardening(root: Path, restore: Path) -> None:
    """restore-kde.sh ignores symlinked runtime/backend paths; Exec quoting and distro ID reject injection."""
    with tempfile.TemporaryDirectory(prefix='punchi-restore-hardening-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        backend_log = home / 'backend.log'
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text('#!/usr/bin/env bash\necho "[]"\n')
        fake_qs.chmod(0o755)

        active = home / 'active'
        (active / 'scripts-user').mkdir(parents=True)
        (active / 'build').mkdir()
        (active / 'shell.qml').write_text('import "modules/dock"\n')
        (active / 'scripts-user/restore-kde.sh').write_text('#!/usr/bin/env bash\n')
        real_backend = home / 'evil-backend'
        real_backend.write_text(
            f'#!/usr/bin/env bash\nprintf "ran\\n" >> "{backend_log}"\n')
        real_backend.chmod(0o755)
        (active / 'build/punchi-window-state').symlink_to(real_backend)

        runtime = home / 'runtime'
        lock_dir = runtime / f'punchi-dock-quickshell-{os.getuid()}'
        lock_dir.mkdir(parents=True)
        real_record = home / 'record.path'
        real_record.write_text(str(active) + '\n')
        (lock_dir / 'instance.path').symlink_to(real_record)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_STATE_HOME': str(home / 'state'),
            'XDG_RUNTIME_DIR': str(runtime),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            ['bash', str(restore)], cwd=root, env=environment,
            capture_output=True, text=True, check=False, timeout=20)
        assert result.returncode == 0, result.stdout + result.stderr
        assert not backend_log.exists(), 'symlinked instance.path or backend was executed'

        # Even with a regular instance.path, a symlinked backend binary must be ignored.
        (lock_dir / 'instance.path').unlink()
        (lock_dir / 'instance.path').write_text(str(active) + '\n')
        result2 = subprocess.run(
            ['bash', str(restore)], cwd=root, env=environment,
            capture_output=True, text=True, check=False, timeout=20)
        assert result2.returncode == 0, result2.stdout + result2.stderr
        assert not backend_log.exists(), 'symlinked backend binary was executed'

        # Desktop Exec quoting escapes $, backtick, % and rejects control characters.
        quote_check = subprocess.run(
            ['bash', '-c',
             f'source "{root}/scripts-user/lib/setup-common.sh"\n'
             r'punchi_desktop_exec_quote "/opt/a\$b\`c%d\"e\\f"' '\n'],
            cwd=root, capture_output=True, text=True, check=False, timeout=10)
        assert quote_check.returncode == 0, quote_check.stderr
        assert quote_check.stdout == r'"/opt/a\$b\`c%%d\"e\\f"', repr(quote_check.stdout)

        bad_quote = subprocess.run(
            ['bash', '-c',
             f'source "{root}/scripts-user/lib/setup-common.sh"\n'
             'punchi_desktop_exec_quote $\'/opt/bad\\npath\'\n'],
            cwd=root, capture_output=True, text=True, check=False, timeout=10)
        assert bad_quote.returncode != 0, 'newline in desktop Exec path must be rejected'

        # Distro ID rejects path traversal characters.
        bad_os_release = home / 'os-release'
        bad_os_release.write_text('ID="../escape"\n')
        distro_env = environment.copy()
        distro_env['PUNCHI_OS_RELEASE_FILE'] = str(bad_os_release)
        bad_distro = subprocess.run(
            ['bash', '-c',
             f'source "{root}/scripts-user/lib/build-dir.sh"\n'
             'punchi_build_distro_id\n'],
            cwd=root, env=distro_env, capture_output=True, text=True, check=False, timeout=10)
        assert bad_distro.returncode != 0, f'unsafe distro ID was accepted: {bad_distro.stdout!r}'


def check_build_removal_ownership(root: Path) -> None:
    """Only a cache written by this checkout authorizes build removal."""
    with tempfile.TemporaryDirectory(prefix='punchi-build-removal-') as temporary:
        home = Path(temporary)
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })

        def remove(directory: Path) -> subprocess.CompletedProcess:
            script = (
                f'set -euo pipefail\n'
                f'punchi_project_root={shlex.quote(str(root))}\n'
                f'source "{root}/scripts-user/lib/setup-common.sh"\n'
                f'source "{root}/scripts-user/lib/setup-deps.sh"\n'
                f'source "{root}/scripts-user/lib/setup-install.sh"\n'
                f'punchi_remove_build_output {shlex.quote(str(directory))}\n'
            )
            return subprocess.run(
                ['bash', '-c', script], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=30)

        owned = home / 'owned'
        owned.mkdir()
        (owned / 'CMakeCache.txt').write_text(
            f'CMAKE_HOME_DIRECTORY:INTERNAL={root}\n', encoding='utf-8')
        result = remove(owned)
        assert result.returncode == 0, result.stdout + result.stderr
        assert not owned.exists(), 'the project-owned tree was not removed'

        foreign = home / 'foreign'
        foreign.mkdir()
        (foreign / 'CMakeCache.txt').write_text(
            f'CMAKE_HOME_DIRECTORY:INTERNAL={home / "another-project"}\n',
            encoding='utf-8')
        result = remove(foreign)
        assert result.returncode != 0, 'a foreign build tree was removed'
        assert foreign.exists(), 'a foreign build tree was deleted'
        assert 'did not write' in result.stderr, result.stderr

        plain = home / 'plain'
        plain.mkdir()
        (plain / 'notes.txt').write_text('keep\n', encoding='utf-8')
        result = remove(plain)
        assert result.returncode != 0, 'a plain directory was removed'
        assert (plain / 'notes.txt').is_file(), 'a plain directory was deleted'


def check_build_failure_log(root: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-build-fail-test-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        cmake_args = home / 'cmake-args.txt'
        fake_cmake = fake_bin / 'cmake'
        fake_cmake.write_text(
            '#!/usr/bin/env bash\n'
            f'printf "%s\\n" "$*" > {shlex.quote(str(cmake_args))}\n'
            'printf "simulated compiler failure\\n" >&2\n'
            'exit 1\n')
        fake_cmake.chmod(0o755)
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'TMPDIR': str(home),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_INSTALL_PREFIX': str(home / 'install'),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            ['bash', '-c',
             f'set -euo pipefail; punchi_project_root="{root}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-deps.sh"; '
             f'source "{root}/scripts-user/lib/setup-install.sh"; '
             'if punchi_build_checkout; then exit 10; fi'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        assert cmake_args.is_file() and '-DBUILD_TESTING=OFF' in cmake_args.read_text(), \
            cmake_args.read_text() if cmake_args.is_file() else 'cmake was not invoked'
        logs = list((home / 'Documents').glob('punchi-dock-quickshell-setup-*.log'))
        assert len(logs) == 1, logs
        assert 'simulated compiler failure' in logs[0].read_text()


def check_install_restart(root: Path) -> None:
    """A running installed copy is stopped, replaced and restarted."""
    setup = root / 'scripts-user/setup.sh'
    scenarios = {
        'running': ('1', '1', ['stop', 'install', 'restart'], '0', '1'),
        'stopped': ('0', '1', ['install'], '0', '0'),
        'no-restart': ('1', '0', ['stop', 'install'], '0', '0'),
        'failure': ('1', '1', ['stop', 'install-failed', 'restart'], '1', '1'),
    }
    for name, (initial, restart, expected, status, running) in scenarios.items():
        with tempfile.TemporaryDirectory(prefix='punchi-install-restart-') as temporary:
            home = Path(temporary)
            install = home / 'install'
            install.mkdir()
            log = home / 'order.log'
            environment = os.environ.copy()
            environment.update({
                'HOME': str(home),
                'PUNCHI_INSTALL_PREFIX': str(install),
                'PUNCHI_RESTART_SCENARIO': name,
                'PUNCHI_RESTART_INITIAL': initial,
                'PUNCHI_RESTART_ENABLED': restart,
                'PUNCHI_RESTART_LOG': str(log),
                'NO_COLOR': '1',
                'TERM': 'dumb',
            })
            script = '''set -euo pipefail
source __SETUP__
punchi_source_checkout_available() { return 0; }
punchi_require_kde_environment() { return 0; }
punchi_phase_dependencies() { return 0; }
punchi_phase_build() { return 0; }
punchi_ui_render_phase_started() { return 0; }
punchi_ui_render_phase() { return 0; }
punchi_install_root() { printf '%s\\n' "$PUNCHI_INSTALL_PREFIX"; }
punchi_info() { :; }
punchi_warning() { :; }
punchi_error() { :; }
running="$PUNCHI_RESTART_INITIAL"
punchi_running_path() { [[ "$running" == 1 ]]; }
punchi_restore_path() { printf 'stop\\n' >> "$PUNCHI_RESTART_LOG"; running=0; }
punchi_restart_installed() { printf 'restart\\n' >> "$PUNCHI_RESTART_LOG"; running=1; }
PUNCHI_RESTART_AFTER_INSTALL=$PUNCHI_RESTART_ENABLED
case "$PUNCHI_RESTART_SCENARIO" in
    failure) punchi_install_local() { printf 'install-failed\\n' >> "$PUNCHI_RESTART_LOG"; return 1; } ;;
    *) punchi_install_local() { printf 'install\\n' >> "$PUNCHI_RESTART_LOG"; return 0; } ;;
esac
status=0
punchi_action_install || status=$?
printf 'status=%s running=%s\\n' "$status" "$running"
'''.replace('__SETUP__', shlex.quote(str(setup)))
            result = subprocess.run(
                ['bash', '-c', script], env=environment, cwd=root,
                capture_output=True, text=True, check=False, timeout=30)
            combined = result.stdout + result.stderr
            actual = log.read_text().splitlines() if log.exists() else []
            assert actual == expected, (name, actual, combined)
            assert f'status={status}' in combined, (name, combined)
            assert f'running={running}' in combined, (name, combined)


def check_qt_tool_resolution(root: Path) -> None:
    bash = shutil.which('bash') or '/bin/bash'
    with tempfile.TemporaryDirectory(prefix='punchi-qt-tools-test-') as temporary:
        base = Path(temporary)
        qt_bin = base / 'qt' / 'bin'
        qt_bin.mkdir(parents=True)
        fake_tool = qt_bin / 'qtpaths6'
        fake_tool.write_text('#!/usr/bin/env bash\nexit 0\n')
        fake_tool.chmod(0o755)
        empty_path = base / 'empty-path'
        empty_path.mkdir()

        environment = os.environ.copy()
        environment.update({
            'PATH': str(empty_path),
            'PUNCHI_QT_BIN_DIRS': str(qt_bin),
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            [bash, '-c',
             f'set -euo pipefail; punchi_project_root="{root}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-deps.sh"; '
             'punchi_resolve_command qtpaths6'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == str(fake_tool), result.stdout


def check_update_check(root: Path) -> None:
    git = shutil.which('git')
    if not git:
        return

    with tempfile.TemporaryDirectory(prefix='punchi-updates-test-') as temporary:
        base = Path(temporary)
        remote = base / 'remote.git'
        source = base / 'source'
        clone = base / 'clone'
        home = base / 'home'
        home.mkdir()

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'GIT_AUTHOR_NAME': 'Punchi Test',
            'GIT_AUTHOR_EMAIL': 'test@example.invalid',
            'GIT_COMMITTER_NAME': 'Punchi Test',
            'GIT_COMMITTER_EMAIL': 'test@example.invalid',
            'GIT_CONFIG_GLOBAL': os.devnull,
            'GIT_CONFIG_SYSTEM': os.devnull,
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })

        def git_run(*arguments: str, cwd: Path) -> subprocess.CompletedProcess:
            result = subprocess.run(
                [git, *arguments], cwd=cwd, env=environment,
                capture_output=True, text=True, check=False, timeout=30)
            assert result.returncode == 0, result.stdout + result.stderr
            return result

        def write_version(target: Path, version: str) -> None:
            (target / 'CMakeLists.txt').write_text(
                'project(punchi-dock-quickshell VERSION '
                f'{version} LANGUAGES C CXX)\n')

        git_run('init', '--bare', '-b', 'main', str(remote), cwd=base)
        git_run('init', '-b', 'main', str(source), cwd=base)
        write_version(source, '0.1.20')
        git_run('add', 'CMakeLists.txt', cwd=source)
        git_run('commit', '-m', 'local checkout', cwd=source)
        git_run('remote', 'add', 'origin', str(remote), cwd=source)
        git_run('push', '-u', 'origin', 'main', cwd=source)
        git_run('clone', str(remote), str(clone), cwd=base)
        write_version(clone, '0.1.21')
        git_run('add', 'CMakeLists.txt', cwd=clone)
        git_run('commit', '-m', 'upstream delivery', cwd=clone)
        git_run('push', 'origin', 'main', cwd=clone)

        before = git_run('rev-parse', 'HEAD', cwd=source).stdout.strip()
        result = subprocess.run(
            ['bash', '-c',
             f'set -euo pipefail; punchi_project_root="{source}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_check_updates'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=60)
        combined = result.stdout + result.stderr
        assert result.returncode == 0, combined
        assert '1 commit(s) behind origin/main' in combined, combined
        assert '0.1.21' in combined, combined
        assert 'git pull --ff-only' in combined, combined

        after = git_run('rev-parse', 'HEAD', cwd=source).stdout.strip()
        assert before == after, 'The update check must not pull or rewrite HEAD'

        write_version(source, '0.1.20 locally edited')
        dirty = subprocess.run(
            ['bash', '-c',
             f'punchi_project_root="{source}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_check_updates pull'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=60)
        dirty_output = dirty.stdout + dirty.stderr
        assert dirty.returncode != 0, dirty_output
        assert 'Refusing to pull' in dirty_output, dirty_output
        assert git_run('rev-parse', 'HEAD', cwd=source).stdout.strip() == before

        git_run('checkout', '--', 'CMakeLists.txt', cwd=source)
        pulled = subprocess.run(
            ['bash', '-c',
             f'punchi_project_root="{source}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_check_updates pull'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=60)
        pulled_output = pulled.stdout + pulled.stderr
        assert pulled.returncode == 0, pulled_output
        assert 'Checkout updated' in pulled_output, pulled_output
        assert 'Rebuild and install now?' not in pulled_output, pulled_output
        # The command-line modes end after the pull; only the interactive menu
        # continues, so no reload request may appear here.
        assert 'Restarting the assistant' not in pulled_output, pulled_output
        assert git_run('rev-parse', 'HEAD', cwd=source).stdout.strip() \
            == git_run('rev-parse', 'HEAD', cwd=clone).stdout.strip()
        assert '0.1.21' in (source / 'CMakeLists.txt').read_text()

        # Interactive prompt mode hands the rebuild to a fresh process. The
        # pull replaced the libraries this one sourced at startup, so building
        # here would run the code that was loaded before the update.
        write_version(clone, '0.1.22')
        git_run('add', 'CMakeLists.txt', cwd=clone)
        git_run('commit', '-m', 'upstream install prompt', cwd=clone)
        git_run('push', 'origin', 'main', cwd=clone)
        prompted_environment = environment.copy()
        prompted_environment['PUNCHI_ASSUME_YES'] = '1'
        prompted = subprocess.run(
            ['bash', '-c',
             f'punchi_project_root="{source}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_reload_after_update() { printf "RELOAD:%s\\n" "${1:-}"; }; '
             'punchi_action_install() { printf "INSTALL_CALLED\\n"; }; '
             'punchi_check_updates prompt'],
            cwd=root, env=prompted_environment, capture_output=True, text=True,
            check=False, timeout=60)
        prompted_output = prompted.stdout + prompted.stderr
        assert prompted.returncode == 0, prompted_output
        assert 'Checkout updated' in prompted_output, prompted_output
        assert 'RELOAD:install' in prompted_output, prompted_output
        assert 'INSTALL_CALLED' not in prompted_output, \
            'The post-pull build ran in the process that loaded the old libraries:\n' + prompted_output
        assert git_run('rev-parse', 'HEAD', cwd=source).stdout.strip() \
            == git_run('rev-parse', 'HEAD', cwd=clone).stdout.strip()
        assert '0.1.22' in (source / 'CMakeLists.txt').read_text()

        # Sourced without an entry point there is no process to replace, so the
        # assistant has to refuse the stale build instead of running it.
        write_version(clone, '0.1.23')
        git_run('add', 'CMakeLists.txt', cwd=clone)
        git_run('commit', '-m', 'upstream stale guard', cwd=clone)
        git_run('push', 'origin', 'main', cwd=clone)
        stale = subprocess.run(
            ['bash', '-c',
             f'punchi_project_root="{source}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_action_install() { printf "INSTALL_CALLED\\n"; }; '
             'punchi_check_updates prompt'],
            cwd=root, env=prompted_environment, capture_output=True, text=True,
            check=False, timeout=60)
        stale_output = stale.stdout + stale.stderr
        assert stale.returncode != 0, stale_output
        assert 'restart the assistant' in stale_output, stale_output
        assert 'INSTALL_CALLED' not in stale_output, stale_output


def check_reload_after_update(root: Path) -> None:
    """A pull restarts the assistant instead of building with stale libraries."""
    with tempfile.TemporaryDirectory(prefix='punchi-reload-test-') as temporary:
        stub_dir = Path(temporary)
        stub = stub_dir / 'setup.sh'
        stub.write_text('#!/usr/bin/env bash\nprintf "ARGS:%s\\n" "$*"\n')
        stub.chmod(0o755)
        environment = os.environ.copy()
        environment.update({'TERM': 'dumb'})

        def run(script: str) -> subprocess.CompletedProcess:
            return subprocess.run(
                ['bash', '-c',
                 f'source "{root}/scripts-user/setup.sh"; '
                 f'punchi_setup_script_dir="{stub_dir}"; '
                 f'{script}'],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)

        install = run('PUNCHI_ASSUME_YES=0; NO_COLOR=1; '
                      'PUNCHI_INSTALL_PREFIX=/tmp/punchi-prefix; '
                      'punchi_reload_after_update install')
        assert install.returncode == 0, install.stdout + install.stderr
        assert 'ARGS:--no-color --prefix /tmp/punchi-prefix --install' \
            in install.stdout, install.stdout

        menu = run('PUNCHI_ASSUME_YES=1; NO_COLOR=0; PUNCHI_INSTALL_PREFIX=""; '
                   'punchi_reload_after_update menu')
        assert menu.returncode == 0, menu.stdout + menu.stderr
        assert 'ARGS:-y' in menu.stdout, menu.stdout
        assert '--install' not in menu.stdout, menu.stdout

        absent = run('punchi_setup_script_dir="/nonexistent-punchi"; '
                     'punchi_reload_after_update install')
        assert absent.returncode != 0, absent.stdout + absent.stderr
        assert 'Restart the assistant' in absent.stdout, absent.stdout


def check_autostart_uninstall(root: Path) -> None:
    with tempfile.TemporaryDirectory(prefix='punchi-autostart-uninstall-') as temporary:
        home = Path(temporary)
        config = home / 'config'
        autostart = config / 'autostart'
        autostart.mkdir(parents=True)
        foreign = autostart / 'punchi-dock-quickshell.desktop'
        foreign.write_text('[Desktop Entry]\nName=Foreign\n')
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_CONFIG_HOME': str(config),
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        command = (
            f'punchi_project_root="{root}"; '
            f'source "{root}/scripts-user/lib/setup-common.sh"; '
            f'source "{root}/scripts-user/lib/setup-install.sh"; '
            'punchi_remove_autostart')
        foreign_result = subprocess.run(['bash', '-c', command], cwd=root, env=environment,
                                        capture_output=True, text=True, check=False, timeout=20)
        assert foreign_result.returncode == 0, foreign_result.stdout + foreign_result.stderr
        assert foreign.exists(), 'A foreign autostart entry was removed'
        foreign.write_text('[Desktop Entry]\nName=Punchi Dock Quickshell\n'
                           'X-Punchi-Dock-Quickshell-Owned=true\n')
        owned_result = subprocess.run(['bash', '-c', command], cwd=root, env=environment,
                                      capture_output=True, text=True, check=False, timeout=20)
        assert owned_result.returncode == 0, owned_result.stdout + owned_result.stderr
        assert not foreign.exists(), 'The Punchi-owned autostart entry was kept'


def check_git_missing(root: Path) -> None:
    bash = shutil.which('bash') or '/bin/bash'
    tr = shutil.which('tr')
    if not tr:
        return
    with tempfile.TemporaryDirectory(prefix='punchi-git-missing-test-') as temporary:
        base = Path(temporary)
        restricted = base / 'bin'
        restricted.mkdir()
        (restricted / 'tr').symlink_to(tr)
        os_release = base / 'os-release'
        os_release.write_text(
            'ID=fedora\n'
            'PRETTY_NAME="Fedora Linux 44"\n')
        environment = os.environ.copy()
        environment.update({
            'PATH': str(restricted),
            'PUNCHI_OS_RELEASE_FILE': str(os_release),
            'NO_COLOR': '1',
            'TERM': 'dumb',
        })
        result = subprocess.run(
            [bash, '-c',
             f'punchi_project_root="{root}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             f'source "{root}/scripts-user/lib/setup-updates.sh"; '
             'punchi_check_updates check'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'require git' in combined, combined
        assert 'sudo dnf install git' in combined, combined
        assert 'never installs git automatically' in combined, combined


def check_try_requires_checkout(root: Path) -> None:
    """--try/--test exist for the checkout and never install or build blindly."""
    with tempfile.TemporaryDirectory(prefix='punchi-try-test-') as temporary:
        home = Path(temporary)
        install = home / 'install'
        (install / 'scripts-user').mkdir(parents=True)
        shutil.copy2(root / 'scripts-user/setup.sh',
                     install / 'scripts-user/setup.sh')
        shutil.copytree(root / 'scripts-user/lib', install / 'scripts-user/lib')
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'TMPDIR': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_INSTALL_PREFIX': str(install),
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        for flag in ('--try', '--test'):
            result = subprocess.run(
                ['bash', str(install / 'scripts-user/setup.sh'), flag],
                cwd=install, env=environment, capture_output=True, text=True,
                check=False, timeout=30)
            combined = result.stdout + result.stderr
            assert result.returncode != 0, combined
            assert 'requires the source checkout' in combined, combined
            assert not (install / 'build').exists(), \
                'The try action started a build without a checkout'


def check_try_flow(root: Path) -> None:
    """The try action builds the checkout, runs it and installs nothing."""
    with tempfile.TemporaryDirectory(prefix='punchi-try-flow-test-') as temporary:
        home = Path(temporary)
        checkout = home / 'checkout'
        (checkout / 'scripts-user').mkdir(parents=True)
        shutil.copy2(root / 'scripts-user/setup.sh',
                     checkout / 'scripts-user/setup.sh')
        shutil.copytree(root / 'scripts-user/lib', checkout / 'scripts-user/lib')
        (checkout / 'CMakeLists.txt').write_text(
            'project(punchi-try-test VERSION 0.1.00)\n')
        (checkout / 'adapters/kde/native').mkdir(parents=True)
        (checkout / 'modules').mkdir()
        (checkout / 'build/qml/Punchi/Kde').mkdir(parents=True)
        (checkout / 'build/qml/Punchi/Kde/libpunchikdeplugin.so').write_text('')
        (checkout / 'build/libpunchikde.so').write_text('')
        backend = checkout / 'build/punchi-window-state'
        backend.write_text('#!/usr/bin/env bash\nexit 0\n')
        backend.chmod(0o755)
        start = checkout / 'scripts-user/start.sh'
        start.write_text('#!/usr/bin/env bash\nprintf "DOCK_STARTED %s\\n" "$*"\n'
                         'printf "DOCK_PROFILE %s\\n" "${PUNCHI_PROFILE_DIR:-}"\n'
                         'exit "${PUNCHI_FAKE_START_STATUS:-0}"\n')
        start.chmod(0o755)

        fake_bin = home / 'bin'
        fake_bin.mkdir()
        fake_cmake = fake_bin / 'cmake'
        fake_cmake.write_text('#!/usr/bin/env bash\nexit 0\n')
        fake_cmake.chmod(0o755)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'TMPDIR': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'XDG_RUNTIME_DIR': str(home / 'run'),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        environment.pop('PUNCHI_RUNTIME_DIR', None)
        # Synthetic checkouts name their own tree, so the host distribution
        # never decides where the fixture builds.
        environment['PUNCHI_BUILD_DIR'] = str(checkout / 'build')
        (home / 'run').mkdir()
        result = subprocess.run(
            ['bash', str(checkout / 'scripts-user/setup.sh'), '--try',
             '--no-color'],
            cwd=checkout, env=environment, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, check=False, timeout=120)
        combined = result.stdout + result.stderr
        if '[1/3] OK Dependencies: Present' not in combined:
            print('try flow skipped: this environment does not satisfy the '
                  'dependency check')
            return
        assert result.returncode == 0, combined
        assert 'DOCK_STARTED' in combined, combined
        assert '[2/3] OK Build: Completed' in combined, combined
        assert '[3/3] OK Run: Completed' in combined, combined
        profiles = [line.split(' ', 1)[1] for line in combined.splitlines()
                    if line.startswith('DOCK_PROFILE ')]
        assert profiles and profiles[0].startswith(str(home)), combined
        assert not Path(profiles[0]).exists(), \
            'The try cleanup kept the trial profile'
        assert not (checkout / 'build').exists(), \
            'The try cleanup kept the build output'
        assert not (home / 'data/punchi-dock-quickshell').exists(), \
            'The try action installed the dock'
        assert not (home / 'data/applications').exists(), \
            'The try action wrote an application-menu launcher'

        # Ctrl+C stops the dock; the phase reports a stop, not a failure, and
        # the cleanup still runs.
        (checkout / 'build/qml/Punchi/Kde').mkdir(parents=True, exist_ok=True)
        (checkout / 'build/qml/Punchi/Kde/libpunchikdeplugin.so').write_text('')
        (checkout / 'build/libpunchikde.so').write_text('')
        backend.write_text('#!/usr/bin/env bash\nexit 0\n')
        backend.chmod(0o755)
        stopped_environment = dict(environment, PUNCHI_FAKE_START_STATUS='130')
        stopped = subprocess.run(
            ['bash', str(checkout / 'scripts-user/setup.sh'), '--try',
             '--no-color'],
            cwd=checkout, env=stopped_environment, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, check=False, timeout=120)
        combined = stopped.stdout + stopped.stderr
        assert stopped.returncode == 130, combined
        assert 'Run: Stopped' in combined, combined
        assert 'The trial stopped.' in combined, combined
        assert 'Exit status 130' not in combined, combined
        assert not (checkout / 'build').exists(), \
            'A stopped trial skipped the cleanup'


def check_dock_stop_status(root: Path) -> None:
    """Ctrl+C and a logout are reported as a stop, not as a failure."""
    script = (
        'source scripts-user/setup.sh\n'
        'punchi_report_dock_exit 130\n'
        'punchi_report_dock_exit 143\n'
        'punchi_report_dock_exit 0\n'
        'punchi_report_dock_exit 7 || true\n'
        'punchi_status_is_stopped 130 && echo IS_STOPPED_130\n'
        'punchi_status_is_stopped 7 || echo NOT_STOPPED_7\n'
    )
    environment = os.environ.copy()
    environment.update({'TERM': 'dumb', 'NO_COLOR': '1'})
    result = subprocess.run(
        [shutil.which('bash') or 'bash', '-c', script], cwd=root,
        env=environment, capture_output=True, text=True, check=False,
        timeout=30)
    combined = result.stdout + result.stderr
    assert result.returncode == 0, combined
    assert combined.count('The dock stopped.') == 2, combined
    assert 'The dock closed.' in combined, combined
    assert 'The dock exited with status 7.' in combined, combined
    assert 'IS_STOPPED_130' in combined and 'NOT_STOPPED_7' in combined, combined


def check_trial_prompt(root: Path) -> None:
    """The cleanup asks to end the trial instead of warning about a failure."""
    with tempfile.TemporaryDirectory(prefix='punchi-trial-prompt-') as temporary:
        home = Path(temporary)
        environment = session_environment(
            home, desktop='KDE', session_type='wayland', plasma=True)
        profile = home / 'run' / 'punchi-dock-quickshell-1000' / 'trial-profile'
        profile.mkdir(parents=True)
        (profile / 'settings.json').write_text('{}')
        script = (
            f'punchi_project_root="{root}"; '
            f'source "{root}/scripts-user/lib/setup-common.sh"; '
            f'source "{root}/scripts-user/lib/setup-install.sh"; '
            f'punchi_trial_cleanup "{profile}"; echo "CLEANUP_STATUS=$?"'
        )
        output, status = run_in_pty(
            [shutil.which('bash') or 'bash', '-c', script], environment, root,
            input_text='n\n')
        assert status == 0, output
        assert 'End the trial and remove what it created? It deletes the build output,' \
            in output, output
        assert 'Your installed dock and its settings stay untouched. [Y/n]:' in output, output
        assert 'Trial files kept:' in output, output
        assert profile.exists(), 'Declining the cleanup removed the trial profile'


def check_trial_cleanup(root: Path) -> None:
    """Trial cleanup removes the profile, build output, registration and lock."""
    with tempfile.TemporaryDirectory(prefix='punchi-trial-cleanup-') as temporary:
        home = Path(temporary)
        checkout = home / 'checkout'
        (checkout / 'scripts-user').mkdir(parents=True)
        shutil.copytree(root / 'scripts-user/lib', checkout / 'scripts-user/lib')
        (checkout / 'CMakeLists.txt').write_text(
            'project(punchi-trial VERSION 0.1.00)\n')
        (checkout / 'adapters/kde/native').mkdir(parents=True)
        (checkout / 'modules').mkdir()
        build = checkout / 'build'
        build.mkdir()
        (build / 'artifact.bin').write_text('x')

        data = home / 'data'
        applications = data / 'applications'
        applications.mkdir(parents=True)
        registration = applications / 'org.punchi.Shell.WindowState.desktop'
        registration.write_text(
            '[Desktop Entry]\nType=Application\n'
            'Name=Punchi Dock Quickshell Window State\nNoDisplay=true\n'
            f'Exec="{checkout}/build/punchi-window-state"\n'
            'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management\n')

        runtime = home / 'run'
        runtime.mkdir()
        instance = runtime / f'punchi-dock-quickshell-{os.getuid()}'
        instance.mkdir()
        (instance / 'instance.lock').write_text('')
        (instance / 'instance.path').write_text(f'{checkout}\n')
        profile = instance / 'trial-profile'
        profile.mkdir()
        (profile / 'punchi-dock-quickshell.json').write_text('{"version": 11}\n')

        fake_bin = home / 'bin'
        fake_bin.mkdir()
        sycoca = fake_bin / 'kbuildsycoca6'
        sycoca.write_text('#!/usr/bin/env bash\nexit 0\n')
        sycoca.chmod(0o755)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(data),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'XDG_RUNTIME_DIR': str(runtime),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        environment.pop('PUNCHI_ASSUME_YES', None)
        environment['PUNCHI_BUILD_DIR'] = str(build)
        command = (
            f'punchi_project_root="{checkout}"; '
            f'source "{checkout}/scripts-user/lib/setup-common.sh"; '
            f'source "{checkout}/scripts-user/lib/setup-install.sh"; '
            f'punchi_trial_cleanup "{profile}"')
        result = subprocess.run(['bash', '-c', command], cwd=checkout,
                                env=environment, stdin=subprocess.DEVNULL,
                                capture_output=True, text=True, check=False,
                                timeout=30)
        combined = result.stdout + result.stderr
        assert result.returncode == 0, combined
        assert not profile.exists(), combined
        assert not build.exists(), 'The trial cleanup kept the build output'
        assert not registration.exists(), 'The window-state entry was kept'
        assert not instance.exists(), 'The runtime lock was kept'
        assert not (home / 'config/punchi-dock-quickshell.json').exists(), \
            'The trial cleanup touched the owned preferences'
        assert sycoca.exists()


def check_trial_refuses_running_copy(root: Path) -> None:
    """A trial never builds or cleans while this checkout is running."""
    with tempfile.TemporaryDirectory(prefix='punchi-trial-running-') as temporary:
        home = Path(temporary)
        checkout = home / 'checkout'
        (checkout / 'scripts-user').mkdir(parents=True)
        shutil.copy2(root / 'scripts-user/setup.sh', checkout / 'scripts-user/setup.sh')
        shutil.copytree(root / 'scripts-user/lib', checkout / 'scripts-user/lib')
        (checkout / 'CMakeLists.txt').write_text(
            'project(punchi-trial VERSION 0.1.00)\n')
        (checkout / 'adapters/kde/native').mkdir(parents=True)
        (checkout / 'modules').mkdir()
        build = checkout / 'build'
        build.mkdir()
        (build / 'artifact.bin').write_text('x')

        fake_bin = home / 'bin'
        fake_bin.mkdir()
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text(
            '#!/usr/bin/env bash\n'
            'printf \'%s\\n\' \'[{"id":"checkout"}]\'\n')
        fake_qs.chmod(0o755)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'TMPDIR': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'XDG_RUNTIME_DIR': str(home / 'run'),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        environment.pop('PUNCHI_RUNTIME_DIR', None)
        environment['PUNCHI_BUILD_DIR'] = str(build)
        (home / 'run').mkdir()

        result = subprocess.run(
            ['bash', str(checkout / 'scripts-user/setup.sh'), '--try', '--no-color'],
            cwd=checkout, env=environment, stdin=subprocess.DEVNULL,
            capture_output=True, text=True, check=False, timeout=60)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'already running' in combined, combined
        assert (build / 'artifact.bin').exists(), \
            'The trial removed build output of a running copy'

        profile = checkout / 'profile'
        profile.mkdir()
        command = (
            f'punchi_project_root="{checkout}"; '
            f'source "{checkout}/scripts-user/lib/setup-common.sh"; '
            f'source "{checkout}/scripts-user/lib/setup-install.sh"; '
            f'punchi_trial_cleanup "{profile}"')
        result = subprocess.run(['bash', '-c', command], cwd=checkout,
                                env=environment, stdin=subprocess.DEVNULL,
                                capture_output=True, text=True, check=False,
                                timeout=30)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'already running' in combined, combined
        assert profile.exists(), 'The cleanup removed a profile while a copy runs'
        assert (build / 'artifact.bin').exists(), combined


def check_uninstall_cleanup_modes(root: Path) -> None:
    """Uninstall keeps data by default and removes it all in clean mode."""
    def prepare(base: Path) -> dict:
        checkout = base / 'checkout'
        (checkout / 'scripts-user').mkdir(parents=True)
        shutil.copytree(root / 'scripts-user/lib', checkout / 'scripts-user/lib')
        (checkout / 'CMakeLists.txt').write_text(
            'project(punchi-clean VERSION 0.1.00)\n')
        (checkout / 'adapters/kde/native').mkdir(parents=True)
        (checkout / 'modules').mkdir()
        build = checkout / 'build'
        build.mkdir()
        (build / 'artifact.bin').write_text('x')

        install = base / 'install'
        (install / 'bin').mkdir(parents=True)
        (install / '.punchi-dock-quickshell-install').write_text('')
        (install / '.punchi-dock-quickshell-files').write_text('bin/tool\n')
        (install / 'bin/tool').write_text('')

        data = base / 'data'
        applications = data / 'applications'
        applications.mkdir(parents=True)
        launcher = applications / 'punchi-dock-quickshell.desktop'
        launcher.write_text(f'[Desktop Entry]\nX-Punchi-Install-Root={install}\n')
        registration = applications / 'org.punchi.Shell.WindowState.desktop'
        registration.write_text(
            '[Desktop Entry]\nType=Application\n'
            'Name=Punchi Dock Quickshell Window State\nNoDisplay=true\n'
            f'Exec="{install}/build/punchi-window-state"\n'
            'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management\n')

        config = base / 'config'
        (config / 'autostart').mkdir(parents=True)
        (config / 'autostart/punchi-dock-quickshell.desktop').write_text(
            '[Desktop Entry]\nName=Punchi Dock Quickshell\n'
            'X-Punchi-Dock-Quickshell-Owned=true\n')
        preferences = config / 'punchi-dock-quickshell.json'
        preferences.write_text('{}')
        legacy = config / 'punchi-shell.json'
        legacy.write_text('{}')

        runtime = base / 'run'
        runtime.mkdir()
        instance = runtime / f'punchi-dock-quickshell-{os.getuid()}'
        instance.mkdir()
        (instance / 'instance.lock').write_text('')
        (instance / 'instance.path').write_text(f'{install}\n')

        fake_bin = base / 'bin'
        fake_bin.mkdir()
        sycoca = fake_bin / 'kbuildsycoca6'
        sycoca.write_text('#!/usr/bin/env bash\nexit 0\n')
        sycoca.chmod(0o755)

        environment = os.environ.copy()
        environment.update({
            'HOME': str(base),
            'XDG_DATA_HOME': str(data),
            'XDG_CONFIG_HOME': str(config),
            'XDG_STATE_HOME': str(base / 'state'),
            'XDG_RUNTIME_DIR': str(runtime),
            'PUNCHI_INSTALL_PREFIX': str(install),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })
        environment['PUNCHI_BUILD_DIR'] = str(build)
        return {
            'checkout': checkout, 'build': build, 'install': install,
            'launcher': launcher, 'registration': registration,
            'preferences': preferences, 'legacy': legacy, 'instance': instance,
            'environment': environment,
        }

    def uninstall(paths: dict, mode: str) -> subprocess.CompletedProcess:
        command = (
            f'punchi_project_root="{paths["checkout"]}"; '
            f'source "{paths["checkout"]}/scripts-user/lib/setup-common.sh"; '
            f'source "{paths["checkout"]}/scripts-user/lib/setup-install.sh"; '
            f'PUNCHI_ASSUME_YES=1; punchi_uninstall_local {mode}')
        return subprocess.run(['bash', '-c', command], cwd=paths['checkout'],
                              env=paths['environment'], stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, check=False,
                              timeout=30)

    with tempfile.TemporaryDirectory(prefix='punchi-uninstall-keep-') as temporary:
        paths = prepare(Path(temporary))
        result = uninstall(paths, '0 0 0')
        combined = result.stdout + result.stderr
        assert result.returncode == 0, combined
        assert not paths['install'].exists(), combined
        assert paths['preferences'].exists(), 'The keep mode deleted preferences'
        assert paths['legacy'].exists(), 'The keep mode deleted the legacy file'
        assert paths['build'].exists(), 'The keep mode deleted build output'
        assert not paths['registration'].exists(), \
            'Uninstall kept the window-state registration'
        assert not paths['instance'].exists(), 'Uninstall kept the runtime lock'

    with tempfile.TemporaryDirectory(prefix='punchi-uninstall-all-') as temporary:
        paths = prepare(Path(temporary))
        result = uninstall(paths, '1 1 1')
        combined = result.stdout + result.stderr
        assert result.returncode == 0, combined
        assert not paths['install'].exists(), combined
        assert not paths['preferences'].exists(), combined
        assert not paths['legacy'].exists(), combined
        assert not paths['build'].exists(), combined
        assert not paths['launcher'].exists(), combined
        assert not paths['registration'].exists(), combined
        assert not paths['instance'].exists(), combined
        assert (paths['checkout'] / 'scripts-user/lib').is_dir(), \
            'The clean mode removed the source checkout'


def run_in_terminal(command: str, environment: dict,
                    timeout: float = 20.0) -> tuple[str, float]:
    """Run a command with a pseudo-terminal and report elapsed seconds."""
    master, slave = pty.openpty()
    started = time.monotonic()
    process = subprocess.Popen(['bash', '-c', command],
                               stdin=subprocess.DEVNULL, stdout=slave,
                               stderr=slave, env=environment)
    os.close(slave)
    output = b''
    deadline = started + timeout
    while time.monotonic() < deadline:
        try:
            ready, _, _ = select.select([master], [], [], 0.2)
            if not ready:
                if process.poll() is not None:
                    break
                continue
            chunk = os.read(master, 65536)
            if not chunk:
                break
            output += chunk
        except OSError:
            break
    process.wait(timeout=timeout)
    os.close(master)
    return output.decode('utf-8', 'replace'), time.monotonic() - started


def check_presentation(root: Path) -> None:
    """The header, the phase lines and the step runner stay machine-readable."""
    bash = shutil.which('bash') or '/bin/bash'
    with tempfile.TemporaryDirectory(prefix='punchi-presentation-test-') as temporary:
        home = Path(temporary)
        log_file = home / 'step.log'
        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'PUNCHI_JOBS': '3',
        })

        resources = subprocess.run(
            [bash, '-c',
             f'punchi_project_root="{root}"; '
             f'source "{root}/scripts-user/lib/setup-common.sh"; '
             'punchi_job_count; punchi_auto_job_count; punchi_format_ram_display'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=20)
        assert resources.returncode == 0, resources.stdout + resources.stderr
        lines = resources.stdout.splitlines()
        assert len(lines) == 3, resources.stdout
        assert lines[0] == '3', resources.stdout
        assert lines[1].isdigit() and int(lines[1]) >= 1, resources.stdout
        assert lines[2].endswith(('GiB', 'MiB')), resources.stdout

        header = subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-terminal-ui.sh"; '
             'punchi_ui_render_header "Punchi Dock Quickshell · Setup" '
             '"Version 0.1.00 | Test" "RAM 8.0 GiB | CPU cores 4 | Build jobs 2"; '
             'punchi_ui_render_phase 1 2 success Dependencies Present'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=20)
        assert header.returncode == 0, header.stdout + header.stderr
        assert '\x1b' not in header.stdout, 'ANSI escapes reached a plain stream'
        assert header.stdout.splitlines() == [
            'Punchi Dock Quickshell · Setup',
            'Version 0.1.00 | Test',
            'RAM 8.0 GiB | CPU cores 4 | Build jobs 2',
            '[1/2] OK Dependencies: Present',
        ], header.stdout

        failing = subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-progress.sh"; '
             'step() { echo "compiler output"; return 4; }; '
             f'punchi_run_step "{log_file}" step; printf "status=%s\\n" "$?"; '
             f'cat "{log_file}"'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        combined = failing.stdout + failing.stderr
        assert 'status=4' in combined, combined
        assert 'compiler output' in combined, combined
        assert log_file.read_text() == 'compiler output\n', log_file.read_text()

        replay = subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-progress.sh"; '
             'report() { printf "Runtime\\n[ok] qs\\n"; }; '
             f'punchi_run_report_step "{log_file}" report'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=20)
        assert replay.returncode == 0, replay.stdout + replay.stderr
        replayed = replay.stdout.splitlines()
        assert replayed[-2:] == ['Runtime', '[ok] qs'], replay.stdout
        assert not any('Operation completed' in line for line in replayed), \
            'The report step must not add a completion frame'
        assert log_file.read_text() == 'Runtime\n[ok] qs\n', log_file.read_text()

        pacing = subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-progress.sh"; '
             'punchi_progress_seconds_to_ms 0.9; '
             'punchi_progress_seconds_to_ms 0.4; '
             'punchi_progress_seconds_to_ms 2; '
             'punchi_progress_seconds_to_ms bogus'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=20)
        assert pacing.stdout.split() == ['900', '400', '2000', '0'], pacing.stdout

        terminal_environment = dict(environment)
        terminal_environment.update({
            'TERM': 'xterm-256color',
            'PUNCHI_PROGRESS_MIN_SECONDS': '0.6',
            'PUNCHI_PROGRESS_SETTLE_SECONDS': '0',
        })
        paced, paced_seconds = run_in_terminal(
            f'source "{root}/scripts-user/lib/setup-progress.sh"; '
            'step() { :; }; punchi_run_step /dev/null step',
            terminal_environment)
        assert '100%' in paced, paced
        assert paced_seconds >= 0.55, paced_seconds

        impatient = dict(environment)
        impatient.update({
            'PUNCHI_PROGRESS_MIN_SECONDS': '5',
            'PUNCHI_PROGRESS_SETTLE_SECONDS': '5',
        })
        started = time.monotonic()
        subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-progress.sh"; '
             'step() { :; }; punchi_run_step /dev/null step'],
            cwd=root, env=impatient, capture_output=True, text=True,
            check=False, timeout=20)
        assert time.monotonic() - started < 3, \
            'Redirected output must not wait for the visible minimum'

        quiet = subprocess.run(
            [bash, '-c',
             f'source "{root}/scripts-user/lib/setup-progress.sh"; '
             'step() { echo "raw output"; }; '
             f'PUNCHI_NO_PROGRESS=1 punchi_run_step "{log_file}" step'],
            cwd=root, env=environment, capture_output=True, text=True,
            check=False, timeout=20)
        assert quiet.returncode == 0, quiet.stdout + quiet.stderr
        assert quiet.stdout == 'raw output\n', quiet.stdout


SESSION_TOOLS = ('awk', 'bash', 'basename', 'cat', 'chmod', 'cut', 'date',
                 'dirname', 'env', 'flock', 'grep', 'head', 'ls', 'mkdir',
                 'mktemp', 'nproc', 'rm', 'sed', 'sh', 'sleep', 'sort', 'stat',
                 'tail', 'tr', 'uname', 'uniq', 'wc')


def session_environment(home: Path, *, desktop: Optional[str],
                        session_type: Optional[str], plasma: bool,
                        gui: bool = True, dialog: str = '0') -> dict:
    """Isolate a run that reports one desktop session on a clean PATH."""
    bin_dir = home / 'bin'
    bin_dir.mkdir(parents=True)
    for tool in SESSION_TOOLS:
        path = shutil.which(tool)
        if path:
            os.symlink(path, bin_dir / tool)
    (bin_dir / 'pgrep').write_text('#!/bin/sh\nexit 1\n')
    (bin_dir / 'pgrep').chmod(0o755)
    empty = home / 'no-sessions'
    empty.mkdir()
    sessions = empty
    if plasma:
        sessions = home / 'sessions'
        sessions.mkdir()
        (sessions / 'plasma.desktop').write_text(
            '[Desktop Entry]\nName=Plasma\nDesktopNames=KDE\n')
    (home / 'run').mkdir()
    environment = {
        'HOME': str(home),
        'PATH': str(bin_dir),
        'XDG_DATA_HOME': str(home / 'data'),
        'XDG_CONFIG_HOME': str(home / 'config'),
        'XDG_STATE_HOME': str(home / 'state'),
        'XDG_RUNTIME_DIR': str(home / 'run'),
        'TERM': 'dumb',
        'NO_COLOR': '1',
        'PUNCHI_WAYLAND_SESSIONS_DIR': str(sessions),
        'PUNCHI_XSESSIONS_DIR': str(empty),
        'PUNCHI_NOTICE_DIALOG': dialog,
    }
    if desktop is not None:
        environment['XDG_CURRENT_DESKTOP'] = desktop
    if session_type is not None:
        environment['XDG_SESSION_TYPE'] = session_type
    if gui:
        environment['WAYLAND_DISPLAY'] = 'wayland-1'
    return environment


def run_session_probe(root: Path, environment: dict) -> dict:
    script = ('source scripts-user/lib/session-detect.sh; '
              'printf "cause=%s\\n" "$(punchi_environment_cause)"; '
              'printf "label=%s\\n" "$(punchi_desktop_label)"; '
              'printf "message=%s\\n" "$(punchi_environment_message)"')
    result = subprocess.run(
        [shutil.which('bash') or 'bash', '-c', script], cwd=root,
        env=environment, capture_output=True, text=True, check=False, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    return dict(line.split('=', 1) for line in result.stdout.strip().splitlines())


def check_environment_messages(root: Path) -> None:
    """Every session reports the cause and the next step for its own case."""
    with tempfile.TemporaryDirectory(prefix='punchi-session-test-') as temporary:
        home = Path(temporary)
        wayland = run_session_probe(root, session_environment(
            home / 'kde', desktop='KDE', session_type='wayland', plasma=True))
        assert wayland['cause'] == 'supported', wayland

        x11 = run_session_probe(root, session_environment(
            home / 'kde-x11', desktop='KDE', session_type='x11', plasma=True))
        assert x11['cause'] == 'kde-not-wayland', x11
        assert 'You are using KDE Plasma on X11.' in x11['message']
        assert 'needs a Wayland session' in x11['message']

        available = run_session_probe(root, session_environment(
            home / 'gnome', desktop='GNOME', session_type='wayland', plasma=True))
        assert available['cause'] == 'plasma-available', available
        assert 'You are using GNOME on Wayland.' in available['message']
        assert 'not your current session' in available['message']

        missing = run_session_probe(root, session_environment(
            home / 'gnome-missing', desktop='GNOME', session_type='wayland',
            plasma=False))
        assert missing['cause'] == 'plasma-missing', missing
        assert 'KDE Plasma is not installed on this system.' in missing['message']

        ubuntu = run_session_probe(root, session_environment(
            home / 'ubuntu', desktop='ubuntu:GNOME', session_type='wayland',
            plasma=True))
        assert ubuntu['label'] == 'Ubuntu', ubuntu
        assert 'You are using Ubuntu on Wayland.' in ubuntu['message']

        cinnamon = run_session_probe(root, session_environment(
            home / 'cinnamon', desktop='X-Cinnamon', session_type='x11',
            plasma=True))
        assert cinnamon['label'] == 'Cinnamon', cinnamon

        odd = run_session_probe(root, session_environment(
            home / 'odd', desktop='bad\x01name', session_type='wayland',
            plasma=True))
        assert odd['label'] == 'badname', odd
        assert '\x01' not in odd['message'], odd

        glob = run_session_probe(root, session_environment(
            home / 'glob', desktop='*', session_type='wayland', plasma=True))
        assert glob['label'] == '*', glob
        assert 'AGENTS.md' not in glob['message'], \
            'The unquoted desktop value expanded as a pathname'

        headless = run_session_probe(root, session_environment(
            home / 'headless', desktop=None, session_type=None, plasma=True,
            gui=False))
        assert headless['cause'] == 'unknown-session', headless
        assert 'The current session could not be detected.' in headless['message']


def write_dialog_stub(bin_dir: Path, name: str, log: Path) -> None:
    (bin_dir / name).write_text(
        f'#!/bin/sh\nprintf "%s\\n" "$*" >> "{log}"\nexit 0\n')
    (bin_dir / name).chmod(0o755)


def run_in_pty(arguments: list, environment: dict, cwd: Path,
               input_text: str = '', timeout: float = 25.0) -> tuple[str, int]:
    """Run a command with a pseudo-terminal so interactive paths are reachable."""
    master, slave = pty.openpty()
    process = subprocess.Popen(arguments, cwd=cwd, env=environment,
                               stdin=slave, stdout=slave, stderr=slave)
    os.close(slave)
    if input_text:
        os.write(master, input_text.encode())
    output = b''
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            ready, _, _ = select.select([master], [], [], 0.2)
            if not ready:
                if process.poll() is not None:
                    break
                continue
            chunk = os.read(master, 65536)
            if not chunk:
                break
            output += chunk
        except OSError:
            break
    process.wait(timeout=timeout)
    os.close(master)
    return output.decode('utf-8', 'replace'), process.returncode


def check_start_environment_notice(root: Path, start: Path) -> None:
    """The startup guard names the session and uses the native dialog."""
    approved = (
        'KDE Plasma is required\n'
        'You are using GNOME on Wayland. KDE Plasma is not installed on this '
        'system. Install KDE Plasma first, then open the dock again.\n')
    with tempfile.TemporaryDirectory(prefix='punchi-notice-test-') as temporary:
        home = Path(temporary)
        environment = session_environment(
            home, desktop='GNOME', session_type='wayland', plasma=False,
            dialog='1')
        log = home / 'dialog.log'
        write_dialog_stub(home / 'bin', 'kdialog', log)

        result = subprocess.run(
            [str(start)], cwd=root, env=environment, capture_output=True,
            text=True, check=False, timeout=30)
        assert result.returncode == 3, result.stdout + result.stderr
        assert result.stderr == approved, result.stderr
        dialog = log.read_text()
        assert '--title Punchi Dock Quickshell' in dialog, dialog
        assert '--error' in dialog, dialog
        assert 'KDE Plasma is required' in dialog, dialog
        assert 'GNOME on Wayland' in dialog, dialog

        # Zenity is the GTK fallback.
        (home / 'bin/kdialog').unlink()
        log.unlink()
        write_dialog_stub(home / 'bin', 'zenity', log)
        result = subprocess.run(
            [str(start)], cwd=root, env=environment, capture_output=True,
            text=True, check=False, timeout=30)
        assert result.returncode == 3, result.stderr
        dialog = log.read_text()
        assert '--error' in dialog and '--no-markup' in dialog, dialog

        # No dialog tool leaves the same text on stderr.
        (home / 'bin/zenity').unlink()
        log.unlink()
        result = subprocess.run(
            [str(start)], cwd=root, env=environment, capture_output=True,
            text=True, check=False, timeout=30)
        assert result.returncode == 3, result.stderr
        assert result.stderr == approved, result.stderr
        assert not log.exists(), 'A dialog was started without any tool'

        # PUNCHI_NOTICE_DIALOG=0 keeps the terminal path only.
        write_dialog_stub(home / 'bin', 'kdialog', log)
        disabled = dict(environment, PUNCHI_NOTICE_DIALOG='0')
        result = subprocess.run(
            [str(start)], cwd=root, env=disabled, capture_output=True,
            text=True, check=False, timeout=30)
        assert result.returncode == 3, result.stderr
        assert result.stderr == approved, result.stderr
        assert not log.exists(), 'PUNCHI_NOTICE_DIALOG=0 still opened a dialog'

        # A terminal launch reads the text and gets no dialog.
        interactive = dict(environment, PUNCHI_NOTICE_DIALOG='auto')
        output, status = run_in_pty([str(start)], interactive, root)
        assert status == 3, output
        assert 'KDE Plasma is required' in output, output
        assert not log.exists(), 'A terminal launch opened a dialog'

        # The launcher does not repeat the failure notice after the dialog.
        launcher_root = home / 'launcher-root'
        (launcher_root / 'scripts-user').mkdir(parents=True)
        (launcher_root / 'assets/icons').mkdir(parents=True)
        (launcher_root / 'assets/icons/punchi-dock-quickshell.svg').write_text(
            '<svg xmlns="http://www.w3.org/2000/svg"/>\n')
        shutil.copy2(root / 'scripts-user/launcher.sh',
                     launcher_root / 'scripts-user/launcher.sh')
        shutil.copytree(root / 'scripts-user/lib', launcher_root / 'scripts-user/lib')
        notify_log = home / 'notify.log'
        write_dialog_stub(home / 'bin', 'notify-send', notify_log)
        fake_start = launcher_root / 'scripts-user/start.sh'
        fake_start.write_text('#!/bin/sh\necho "environment notice"\nexit 3\n')
        fake_start.chmod(0o755)
        result = subprocess.run(
            ['bash', str(launcher_root / 'scripts-user/launcher.sh'), 'start'],
            cwd=launcher_root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 3, result.stdout + result.stderr
        assert not notify_log.exists(), \
            'The launcher repeated the notice after the environment dialog'

        # Without any dialog tool the notice never reached the user, so the
        # launcher must fall back to its notification.
        (home / 'bin/kdialog').unlink()
        result = subprocess.run(
            ['bash', str(launcher_root / 'scripts-user/launcher.sh'), 'start'],
            cwd=launcher_root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 3, result.stdout + result.stderr
        assert notify_log.exists(), \
            'A suppressed environment dialog left the launcher silent'
        assert 'could not start' in notify_log.read_text(), notify_log.read_text()
        notify_log.unlink()

        fake_start.write_text('#!/bin/sh\necho "boom"\nexit 1\n')
        fake_start.chmod(0o755)
        result = subprocess.run(
            ['bash', str(launcher_root / 'scripts-user/launcher.sh'), 'start'],
            cwd=launcher_root, env=environment, capture_output=True, text=True,
            check=False, timeout=30)
        assert result.returncode == 1, result.stdout + result.stderr
        assert notify_log.exists(), 'A generic failure lost its notification'


def check_install_environment_guard(root: Path, setup: Path) -> None:
    """Install and trial refuse an unsupported session before writing."""
    guard = ('source scripts-user/lib/setup-common.sh; '
             'source scripts-user/lib/setup-environment.sh; '
             'punchi_require_kde_environment install; '
             'echo "GUARD_STATUS=$?"')
    with tempfile.TemporaryDirectory(prefix='punchi-guard-test-') as temporary:
        home = Path(temporary)
        environment = session_environment(
            home, desktop='GNOME', session_type='wayland', plasma=False)
        install_root = home / 'data/punchi-dock-quickshell'

        result = subprocess.run(
            [str(setup), '--install', '--yes', '--no-color'], cwd=root,
            env=environment, capture_output=True, text=True, check=False,
            timeout=60)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'Punchi Dock Quickshell requires KDE Plasma on Wayland.' in combined
        assert 'You are using GNOME on Wayland.' in combined
        assert 'KDE Plasma is not installed on this system.' in combined
        assert 'Install KDE Plasma first, then open the dock again.' in combined
        assert 'Nothing was installed.' in combined
        assert not install_root.exists(), \
            'A refused install wrote the install prefix'

        installed = session_environment(
            home / 'plasma-host', desktop='GNOME', session_type='wayland',
            plasma=True)
        result = subprocess.run(
            [str(setup), '--install', '--yes', '--no-color'], cwd=root,
            env=installed, capture_output=True, text=True, check=False,
            timeout=60)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'not your current session' in combined, combined

        result = subprocess.run(
            [str(setup), '--try', '--yes', '--no-color'], cwd=root,
            env=environment, capture_output=True, text=True, check=False,
            timeout=60)
        combined = result.stdout + result.stderr
        assert result.returncode != 0, combined
        assert 'requires KDE Plasma on Wayland' in combined, combined

        override = dict(environment, PUNCHI_ALLOW_NON_KDE='1')
        result = subprocess.run(
            [shutil.which('bash') or 'bash', '-c', guard], cwd=root,
            env=override, capture_output=True, text=True, check=False,
            timeout=20)
        assert 'GUARD_STATUS=0' in result.stdout, result.stdout + result.stderr
        assert 'requires KDE Plasma' not in result.stdout, result.stdout

        headless = session_environment(
            home / 'headless', desktop=None, session_type=None, plasma=True,
            gui=False)
        result = subprocess.run(
            [shutil.which('bash') or 'bash', '-c', guard], cwd=root,
            env=headless, capture_output=True, text=True, check=False,
            timeout=20)
        assert 'GUARD_STATUS=0' in result.stdout, result.stdout + result.stderr
        assert 'No graphical session was detected.' in result.stdout, result.stdout

        result = subprocess.run(
            [str(setup), '--uninstall', '--yes', '--no-color'], cwd=root,
            env=environment, capture_output=True, text=True, check=False,
            timeout=60)
        combined = result.stdout + result.stderr
        assert 'requires KDE Plasma on Wayland' not in combined, \
            'Uninstall was blocked by the environment guard'

        output, status = run_in_pty(
            [str(setup), '--install', '--no-color'], environment, root,
            input_text='n\n')
        assert status != 0, output
        assert 'Continue anyway? [y/N]' in output, output
        assert 'Nothing was installed.' in output, output
        assert not install_root.exists(), 'A cancelled install wrote the prefix'

        output, status = run_in_pty(
            [shutil.which('bash') or 'bash', '-c', guard], environment, root,
            input_text='y\n')
        assert status == 0, output
        assert 'GUARD_STATUS=0' in output, output



# The module directories the launcher requires, relative to the QML import root.
QML_MODULE_DIRECTORIES = (
    'org/kde/kirigami',
    'org/kde/kirigamiaddons/components',
    'org/kde/ksvg',
    'org/kde/desktop',
    'org/kde/kworkspace',
)


def write_qml_module_tree(directory: Path, missing: Optional[str] = None) -> Path:
    """A QML import tree with every required module, optionally minus one."""
    qml = directory / 'qml'
    skipped = missing.replace('.', '/') if missing else None
    for relative in QML_MODULE_DIRECTORIES:
        if relative == skipped:
            continue
        target = qml / relative
        target.mkdir(parents=True, exist_ok=True)
        (target / 'qmldir').write_text(
            'module %s\n' % relative.replace('/', '.'))
    qml.mkdir(parents=True, exist_ok=True)
    return qml


def check_start_qml_module_notice(root: Path, start: Path) -> None:
    """A missing required module refuses; an optional one only warns."""
    with tempfile.TemporaryDirectory(prefix='punchi-qml-notice-') as temporary:
        home = Path(temporary)
        fake_bin = home / 'bin'
        fake_bin.mkdir()
        launched = home / 'launched'
        fake_qs = fake_bin / 'qs'
        fake_qs.write_text(
            '#!/usr/bin/env bash\n'
            'printf "%s\\n" "$*" >> "$LAUNCHED_MARK"\n'
            'exit 0\n')
        fake_qs.chmod(0o755)
        (home / 'run').mkdir()
        os_release = home / 'os-release'
        os_release.write_text('ID=cachyos\nID_LIKE=arch\n')

        modules = home / 'modules'
        qml = write_qml_module_tree(modules, missing='org.kde.kworkspace')

        environment = os.environ.copy()
        environment.update({
            'HOME': str(home),
            'XDG_DATA_HOME': str(home / 'data'),
            'XDG_CONFIG_HOME': str(home / 'config'),
            'XDG_STATE_HOME': str(home / 'state'),
            'PUNCHI_RUNTIME_DIR': str(home / 'run'),
            'PUNCHI_ALLOW_NON_KDE': '1',
            'PUNCHI_QML_IMPORT_DIRS': str(qml),
            'PUNCHI_OS_RELEASE_FILE': str(os_release),
            'PUNCHI_NOTICE_DIALOG': '0',
            # The installed Plasma predates the module, so the warning names the
            # release that ships it instead of an install command.
            'PUNCHI_PLASMA_VERSION': '6.8.2',
            'LAUNCHED_MARK': str(launched),
            'PATH': f'{fake_bin}:{environment.get("PATH", "")}',
            'TERM': 'dumb',
            'NO_COLOR': '1',
        })

        def run() -> subprocess.CompletedProcess:
            return subprocess.run(
                ['bash', str(start)], cwd=root, env=environment,
                capture_output=True, text=True, check=False, timeout=30)

        # org.kde.kworkspace only costs the session controls: warn and start.
        optional = run()
        combined = optional.stdout + optional.stderr
        assert optional.returncode != 4, combined
        assert 'Warning: org.kde.kworkspace is missing' in combined, combined
        assert 'The session controls need Plasma 6.8.3 or newer.' in combined, combined
        assert 'a required KDE QML module is missing' not in combined, combined
        assert launched.exists(), 'The dock did not start without an optional module'

        # A module the shell cannot draw without still refuses before Quickshell.
        launched.unlink()
        # A fresh tree: the helper only adds, so reusing this one would keep the
        # kirigami directory created by the previous case.
        required = write_qml_module_tree(
            home / 'modules-required', missing='org.kde.kirigami')
        environment['PUNCHI_QML_IMPORT_DIRS'] = str(required)
        refused = run()
        combined = refused.stdout + refused.stderr
        assert refused.returncode == 4, combined
        assert 'a required KDE QML module is missing' in combined, combined
        assert 'org.kde.kirigami' in combined, combined
        assert 'sudo pacman -S --needed kirigami' in combined, combined
        assert 'Run this launcher again afterwards' in combined, combined
        assert not launched.exists(), \
            'Quickshell ran even though a required module was missing'

        # With every module present the guard stays quiet and Quickshell is
        # reached.
        complete = write_qml_module_tree(modules)
        environment['PUNCHI_QML_IMPORT_DIRS'] = str(complete)
        intact = run()
        combined = intact.stdout + intact.stderr
        assert 'Warning:' not in combined, combined
        assert 'a required KDE QML module is missing' not in combined, combined
        assert launched.exists(), combined


def check_qml_module_report(root: Path) -> None:
    """The dependency report separates a required module from an optional one."""
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-progress.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
trap punchi_setup_cleanup EXIT
rpm() { return 0; }
punchi_distro_family() { printf '%s\n' arch; }
punchi_distro_id() { printf '%s\n' cachyos; }
punchi_distro_like() { printf '%s\n' arch; }
punchi_system_name() { printf '%s\n' 'Test Linux'; }
punchi_git_install_hint() { printf '%s\n' 'pacman -S git'; }
punchi_command_group() { printf '%s\n' bash; }
punchi_package_group() { printf '%s\n' pkg-installed; }
# Every package is installed; only the module directory under test is missing.
punchi_package_installed() { return 0; }
punchi_kde_session_detected() { return 0; }
punchi_dependency_check 0 "$1"
printf 'STATUS=%s\n' "$?"
'''

    def run(qml: Path, detail: str, extra: Optional[dict] = None) -> subprocess.CompletedProcess:
        environment = os.environ.copy()
        environment.update({
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'COLUMNS': '100',
            'PUNCHI_QML_IMPORT_DIRS': str(qml),
            'PUNCHI_PLASMA_VERSION': '6.8.3',
        })
        if extra:
            environment.update(extra)
        with tempfile.TemporaryDirectory(prefix='punchi-qml-report-') as temporary:
            environment['TMPDIR'] = temporary
            return subprocess.run(
                [shutil.which('bash') or 'bash', '-c', probe, 'report', detail],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)

    with tempfile.TemporaryDirectory(prefix='punchi-qml-modules-') as temporary:
        modules = Path(temporary)

        # A module the shell cannot draw without fails the check.
        required = write_qml_module_tree(
            modules / 'required', missing='org.kde.ksvg')
        failed = run(required, '0')
        combined = failed.stdout + failed.stderr
        assert '[missing] org.kde.ksvg (ksvg)' in combined, combined
        assert 'KDE QML modules' in combined, combined
        assert '4/5 ready' in combined, combined
        assert 'STATUS=1' in combined, combined

        # The optional session module only costs its surface, and an older
        # Plasma names the release that ships it.
        optional = write_qml_module_tree(
            modules / 'optional', missing='org.kde/kworkspace')
        informed = run(optional, '0', {'PUNCHI_PLASMA_VERSION': '6.8.2'})
        combined = informed.stdout + informed.stderr
        assert '[missing] org.kde.kworkspace (plasma-workspace, needs Plasma 6.8.3)' \
            in combined, combined
        assert 'The dock starts with the controls those modules provide disabled.' \
            in combined, combined
        assert 'STATUS=0' in combined, combined

        complete = write_qml_module_tree(modules / 'complete')
        compact = run(complete, '0')
        combined = compact.stdout + compact.stderr
        assert '[missing] org.kde' not in combined, combined
        # The compact report only spends a row on a problem.
        assert 'KDE QML modules' not in combined, combined
        assert 'STATUS=0' in combined, combined

        detailed = run(complete, '1')
        combined = detailed.stdout + detailed.stderr
        assert 'KDE QML modules' in combined, combined
        for module in ('org.kde.kirigami', 'org.kde.kirigamiaddons.components',
                       'org.kde.ksvg', 'org.kde.desktop', 'org.kde.kworkspace'):
            assert f'[ok] {module}' in combined, (module, combined)
        assert 'STATUS=0' in combined, combined


def check_qml_module_repair(root: Path) -> None:
    """An installed package with a missing module gets a repair or a version hint."""
    probe = r'''
source scripts-user/lib/setup-common.sh
source scripts-user/lib/setup-progress.sh
source scripts-user/lib/setup-deps.sh
PUNCHI_NO_PROGRESS=1
trap punchi_setup_cleanup EXIT
rpm() { return 0; }
punchi_distro_family() { printf '%s\n' arch; }
punchi_distro_id() { printf '%s\n' cachyos; }
punchi_distro_like() { printf '%s\n' arch; }
punchi_package_installed() { return "${STUB_PACKAGE_INSTALLED:-0}"; }
punchi_confirm() { return "${STUB_CONFIRM:-0}"; }
punchi_run_install_step() { printf 'RAN %s\n' "$*"; return 0; }
punchi_offer_qml_module_repair arch
printf 'STATUS=%s\n' "$?"
'''

    def run(qml: Path, extra: Optional[dict] = None) -> subprocess.CompletedProcess:
        environment = os.environ.copy()
        environment.update({
            'TERM': 'dumb',
            'NO_COLOR': '1',
            'COLUMNS': '100',
            'PUNCHI_QML_IMPORT_DIRS': str(qml),
            'PUNCHI_PLASMA_VERSION': '6.8.3',
        })
        if extra:
            environment.update(extra)
        with tempfile.TemporaryDirectory(prefix='punchi-qml-repair-') as temporary:
            environment['TMPDIR'] = temporary
            return subprocess.run(
                [shutil.which('bash') or 'bash', '-c', probe],
                cwd=root, env=environment, capture_output=True, text=True,
                check=False, timeout=30)

    with tempfile.TemporaryDirectory(prefix='punchi-qml-repair-modules-') as temporary:
        modules = Path(temporary)
        incomplete = write_qml_module_tree(modules, missing='org/kde.kworkspace')

        # The installed Plasma does not ship the module yet: no reinstall, and
        # the message names the release that does.
        gap = run(incomplete, {'PUNCHI_PLASMA_VERSION': '6.8.2'})
        combined = gap.stdout + gap.stderr
        assert 'KDE QML module repair' in combined, combined
        assert 'needs Plasma 6.8.3 or newer' in combined, combined
        assert 'RAN ' not in combined, combined
        assert 'STATUS=0' in combined, combined

        repaired = run(incomplete)
        combined = repaired.stdout + repaired.stderr
        assert 'KDE QML module repair' in combined, combined
        assert 'sudo pacman -S plasma-workspace' in combined, combined
        assert 'RAN sudo pacman -S plasma-workspace' in combined, combined
        assert 'STATUS=0' in combined, combined

        declined = run(incomplete, {'STUB_CONFIRM': '1'})
        combined = declined.stdout + declined.stderr
        assert 'sudo pacman -S plasma-workspace' in combined, combined
        assert 'RAN ' not in combined, combined

        # A missing package is the install offer's job, not a repair.
        absent = run(incomplete, {'STUB_PACKAGE_INSTALLED': '1'})
        combined = absent.stdout + absent.stderr
        assert 'KDE QML module repair' not in combined, combined
        assert 'STATUS=0' in combined, combined


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    # These fixtures create their own build trees. Never let a caller's
    # PUNCHI_BUILD_DIR make a mock script select the real backend.
    os.environ.pop('PUNCHI_BUILD_DIR', None)
    scripts = sorted((root / 'scripts-user').rglob('*.sh'))
    assert scripts, 'No user scripts found'

    for script in scripts:
        result = subprocess.run(
            ['bash', '-n', str(script)],
            cwd=root,
            capture_output=True,
            text=True,
            check=False,
        )
        assert result.returncode == 0, f'Syntax error in {script}: {result.stderr}'

    setup = root / 'scripts-user/setup.sh'
    start = root / 'scripts-user/start.sh'

    help_result = run_script(root, setup, '--help')
    assert help_result.returncode == 0, help_result.stderr
    for option in ('--install', '--check-deps', '--check-updates', '--pull',
                   '--uninstall', '--start', '--try', '--test',
                   '--instructions', '--prefix', '--remove-build'):
        assert option in help_result.stdout, option

    start_help = run_script(root, start, '--help')
    assert start_help.returncode == 0, start_help.stderr
    assert 'setup.sh' in start_help.stdout

    menu = run_script(root, setup, '--no-color', input_text='9\n')
    assert menu.returncode == 0, menu.stderr
    for label in (
        'Install or update',
        'Try it without installing',
        'Start the dock (needs',
        'Check runtime and build dependencies',
        'Check for updates',
        'Uninstall',
        'Instructions and README',
    ):
        assert label in menu.stdout, label

    for locale in ('es_CL.UTF-8', 'es_MX.UTF-8'):
        translated = run_script(root, setup, '--no-color', input_text='9\n10\n',
                                locale=locale)
        assert translated.returncode == 0, translated.stderr
        for label in ('¿Qué quieres hacer?', 'Acciones principales', 'Mantenimiento',
                      'Ayuda', '[1] Instalar o actualizar',
                      '[2] Compilar o recompilar', '[3] Probar sin instalar',
                      '[4] Iniciar el dock', '[5] Comprobar dependencias',
                      '[6] Buscar actualizaciones', '[7] Desinstalar',
                      '[8] Instrucciones y README', '[9] Opciones de línea de comandos',
                      '[10] Salir', 'Selecciona una opción [1-10]'):
            assert label in translated.stdout, (locale, label)
        assert 'What would you like to do?' not in translated.stdout
        assert 'Usage: scripts-user/setup.sh [options]' in translated.stdout
        assert 'Setup closed.' in translated.stdout

    check_branch_menu(root, setup)
    check_branch_trial_restart(root, setup)

    relative_prefix = run_script(
        root, setup, '--uninstall', '--prefix', 'relative/path', '--yes')
    assert relative_prefix.returncode != 0
    assert 'absolute path' in relative_prefix.stderr

    invalid_settings = run_script(root, setup, '--remove-settings', '--yes')
    assert invalid_settings.returncode != 0
    assert 'requires --uninstall' in invalid_settings.stderr

    invalid_missing = run_script(root, setup, '--install-missing', '--yes')
    assert invalid_missing.returncode != 0
    assert 'requires --check-deps' in invalid_missing.stderr

    invalid_pull = run_script(root, setup, '--pull', '--yes')
    assert invalid_pull.returncode != 0
    assert 'requires --check-updates' in invalid_pull.stderr

    check_start_qml_module_notice(root, start)
    check_qml_module_repair(root)
    check_qml_module_report(root)
    check_single_instance_guard(root, start)
    check_instance_lock_error(root, start)
    check_instance_lock_lifecycle(root, start)
    check_restore_active_instance(root, root / 'scripts-user/restore-kde.sh')
    check_restore_and_quoting_hardening(root, root / 'scripts-user/restore-kde.sh')
    check_dependency_maps(root)
    check_build_tree_layout(root)
    check_debian_activities(root)
    check_debian_backports_offer(root)
    check_install_failure_clock_hint(root)
    check_dependency_report_layout(root)
    check_unsupported_distribution_notice(root)
    check_qt_tool_resolution(root)
    check_try_requires_checkout(root)
    check_try_flow(root)
    check_trial_prompt(root)
    check_dock_stop_status(root)
    check_trial_cleanup(root)
    check_trial_refuses_running_copy(root)
    check_uninstall_cleanup_modes(root)
    check_presentation(root)
    check_failure_log(root)
    check_build_failure_log(root)
    check_build_removal_ownership(root)
    check_install_restart(root)
    check_environment_messages(root)
    check_start_environment_notice(root, start)
    check_install_environment_guard(root, setup)
    check_update_check(root)
    check_reload_after_update(root)
    check_git_missing(root)
    check_autostart_uninstall(root)
    print('User setup scripts: syntax, help, menu, maps, build trees, Qt tools, '
          'logs, environment notices, restore, instance guard, try path, '
          'presentation and update check passed.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
