#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
for punchi_library in session-detect notice-dialog build-dir distro qml-modules; do
    if [[ ! -r "$project_root/scripts-user/lib/$punchi_library.sh" ]]; then
        printf 'Punchi Dock Quickshell is incomplete: scripts-user/lib/%s.sh is missing. Reinstall it.\n' \
            "$punchi_library" >&2
        exit 1
    fi
done
unset punchi_library
# shellcheck source=lib/session-detect.sh
source "$project_root/scripts-user/lib/session-detect.sh"
# shellcheck source=lib/notice-dialog.sh
source "$project_root/scripts-user/lib/notice-dialog.sh"
# shellcheck source=lib/build-dir.sh
source "$project_root/scripts-user/lib/build-dir.sh"
# shellcheck source=lib/distro.sh
source "$project_root/scripts-user/lib/distro.sh"
# shellcheck source=lib/qml-modules.sh
source "$project_root/scripts-user/lib/qml-modules.sh"
usage() {
    printf '%s\n' 'Usage: start.sh [reserve|autohide|dodge-windows|overlay]'
    printf '%s\n' 'Starts Punchi Dock Quickshell in the foreground. Plasma stays running.'
    printf '%s\n' 'Run scripts-user/setup.sh for the guided install/update menu.'
}
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi
if (($# > 1)); then
    usage >&2
    exit 2
fi
panel_mode="${1:-${PUNCHI_DOCK_MODE:-}}"
case "$panel_mode" in
    desktop) panel_mode="dodge-windows" ;; # Legacy below-windows setting.
    ""|overlay|reserve|autohide|dodge-windows) ;;
    *) printf '%s\n' 'Invalid panel mode.' >&2; exit 2 ;;
esac
# The session decides whether this dock can run at all, so it is checked
# before the runtime dependencies.
if [[ "${PUNCHI_ALLOW_NON_KDE:-0}" != "1" ]] && ! punchi_environment_supported; then
    notice_text="$(punchi_environment_notice_text)"
    printf '%s\n' "$notice_text" >&2
    punchi_show_notice "Punchi Dock Quickshell" "$notice_text" || true
    exit 3
fi

if ! command -v qs >/dev/null 2>&1; then
    printf '%s\n' 'Quickshell is required. Install it before starting Punchi Dock Quickshell.' >&2
    exit 1
fi

# Quickshell reports a missing QML module as a raw configuration load failure,
# which reads like a broken installation. Name the module and its package
# before the shell starts, so the notice matches the rest of the launcher.
# A module that only costs one surface warns instead of refusing to start.
qml_family="$(punchi_current_distro_family)"
qml_notice="$(punchi_missing_qml_module_notice_text "$qml_family" || true)"
if [[ -n "$qml_notice" ]]; then
    printf '%s\n' "$qml_notice" >&2
    punchi_show_notice "$punchi_notice_title" "$qml_notice" || true
    exit 4
fi
qml_warning="$(punchi_optional_qml_module_warning_text "$qml_family" || true)"
if [[ -n "$qml_warning" ]]; then
    printf '%s\n' "$qml_warning" >&2
fi
unset qml_family qml_notice qml_warning

punchi_running() {
    local path="${1:?path is required}"
    local output=""
    if ! output="$(qs list --path "$path" --json 2>/dev/null)"; then
        return 1
    fi
    [[ -n "$output" ]] || return 1
    if [[ "$output" == '[]' || "$output" == 'No running instances for '* ]]; then
        return 1
    fi
    return 0
}

existing_registration_root() {
    local registration="${XDG_DATA_HOME:-$HOME/.local/share}/applications/org.punchi.Shell.WindowState.desktop"
    local executable=""
    local root=""
    if [[ ! -f "$registration" || -L "$registration" ]]; then
        return 1
    fi
    executable="$(sed -n 's/^Exec="\(.*\)"$/\1/p' "$registration" | head -n 1)"
    [[ -n "$executable" ]] || return 1
    case "$executable" in
        */build/punchi-window-state|*/build/dev/punchi-window-state|*/build/build-*/punchi-window-state)
            root="${executable%/build/*}"
            ;;
        *)
            return 1
            ;;
    esac
    [[ -n "$root" && "$root" != "$project_root" ]] || return 1
    punchi_running "$root" || return 1
    printf '%s\n' "$root"
}

acquire_instance_lock() {
    local runtime_root="${PUNCHI_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-}}"
    local lock_dir=""
    local lock_file=""
    local instance_file=""
    local running_path=""

    if [[ -z "$runtime_root" || ! -d "$runtime_root" ]]; then
        runtime_root="${TMPDIR:-/tmp}"
    fi
    lock_dir="$runtime_root/punchi-dock-quickshell-$UID"
    if [[ ! -d "$lock_dir" ]]; then
        mkdir -m 700 -- "$lock_dir" 2>/dev/null || true
    fi
    if [[ ! -d "$lock_dir" || -L "$lock_dir" || ! -O "$lock_dir" ]]; then
        printf '%s\n' 'Warning: the runtime lock directory is unavailable; duplicate detection is limited.' >&2
        return 0
    fi
    if ! command -v flock >/dev/null 2>&1; then
        printf '%s\n' 'Warning: flock is unavailable; duplicate detection is limited.' >&2
        return 0
    fi

    lock_file="$lock_dir/instance.lock"
    instance_file="$lock_dir/instance.path"
    # Keep the lock in a dedicated flock process. With -o the command child
    # does not inherit the lock descriptor, so neither Quickshell nor the
    # applications it launches (KRunner, Discover, ...) can keep the instance
    # locked after Punchi exits. The holder watches this shell's PID; after
    # `exec qs` that PID is the running dock, and the holder releases the lock
    # as soon as the dock process exits.
    local parent_pid=$$
    local ready_file="$lock_dir/.instance-lock-ready.$$"
    local holder_command=""
    local holder_pid=""
    local acquired=0
    local holder_status=0
    local attempt=0
    holder_command=": > $(printf '%q' "$ready_file"); if command -v python3 >/dev/null 2>&1 && python3 -c 'import os,select,sys; fd=os.pidfd_open(int(sys.argv[1]),0); p=select.poll(); p.register(fd,select.POLLIN); p.poll()' $parent_pid 2>/dev/null; then exit 0; fi; while kill -0 $parent_pid 2>/dev/null; do if [[ -r /proc/$parent_pid/stat ]]; then read -r stat_line < /proc/$parent_pid/stat 2>/dev/null || break; stat_rest=\${stat_line##*) }; [[ \${stat_rest:0:1} == Z ]] && break; else state=\$(ps -o stat= -p $parent_pid 2>/dev/null || true); [[ -z \"\$state\" || \"\$state\" == Z* ]] && break; fi; sleep 0.2; done"
    # flock -c selects $SHELL, which may be Fish or another non-Bash shell.
    # Execute Bash explicitly and reserve a distinct status for contention.
    flock -n -o -E 75 "$lock_file" bash -c "$holder_command" >/dev/null &
    holder_pid=$!
    for ((attempt = 0; attempt < 100; attempt++)); do
        if [[ -e "$ready_file" ]]; then
            acquired=1
            break
        fi
        if ! kill -0 "$holder_pid" 2>/dev/null; then
            break
        fi
        sleep 0.02
    done
    rm -f -- "$ready_file" 2>/dev/null || true
    if ((acquired == 0)); then
        # A failed or late confirmation must not leave the launcher waiting on
        # the holder while the holder waits for the launcher. Stop only our
        # holder, reap it with a bound, then report the duplicate/startup error.
        if kill -0 "$holder_pid" 2>/dev/null; then
            kill "$holder_pid" 2>/dev/null || true
        fi
        for ((attempt = 0; attempt < 100; attempt++)); do
            if ! kill -0 "$holder_pid" 2>/dev/null; then
                break
            fi
            sleep 0.02
        done
        if kill -0 "$holder_pid" 2>/dev/null; then
            kill -9 "$holder_pid" 2>/dev/null || true
        fi
        wait "$holder_pid" 2>/dev/null || holder_status=$?
        rm -f -- "$ready_file" 2>/dev/null || true
        if ((holder_status != 75)); then
            printf 'Punchi Dock Quickshell startup lock failed (exit %s).\n' "$holder_status" >&2
            exit 1
        fi
        running_path=""
        if [[ -r "$instance_file" ]]; then
            IFS= read -r running_path < "$instance_file" || true
        fi
        if [[ -n "$running_path" ]]; then
            printf 'Punchi Dock Quickshell is already running from:\n  %s\n' "$running_path" >&2
            printf 'Stop it first:\n  %s/scripts-user/restore-kde.sh\n' "$running_path" >&2
        else
            printf '%s\n' 'Punchi Dock Quickshell is already starting.' >&2
        fi
        exit 1
    fi
    printf '%s\n' "$project_root" > "$instance_file" 2>/dev/null || true
}

if punchi_running "$project_root"; then
    if (($# > 0)); then
        qs ipc --path "$project_root" call dock setMode "$panel_mode" >/dev/null
    fi
    exec qs ipc --path "$project_root" call dock revealDock
fi

acquire_instance_lock

if existing_root="$(existing_registration_root)"; then
    printf 'Punchi Dock Quickshell is already running from:\n  %s\n' "$existing_root" >&2
    printf 'Stop it first:\n  %s/scripts-user/restore-kde.sh\n' "$existing_root" >&2
    exit 1
fi

export PUNCHI_DOCK_MODE="$panel_mode"
build_dir="$(punchi_build_dir_existing)" || build_dir="$(punchi_build_dir)"
qml_root="$build_dir/qml"
if [[ ! -f "$qml_root/Punchi/Kde/libpunchikdeplugin.so" ]]; then
    qml_root="$project_root/qml"
fi
if [[ ! -f "$qml_root/Punchi/Kde/libpunchikdeplugin.so" ]]; then
    printf 'Build the KDE launcher first: cmake -S . -B %s && cmake --build %s\n' \
        "$build_dir" "$build_dir" >&2
    exit 1
fi
# The plugin loads this library from a relative path; a build that was only
# partially replaced would otherwise fail later with a missing QML type.
if [[ ! -f "$qml_root/Punchi/Kde/libpunchikde.so" \
    && ! -f "$build_dir/libpunchikde.so" ]]; then
    printf 'The native QML library is missing. Rebuild and reinstall: cmake --build %s\n' \
        "$build_dir" >&2
    exit 1
fi
backend="$build_dir/punchi-window-state"
if [[ ! -x "$backend" ]]; then
    backend="$project_root/../../libexec/punchi-dock-quickshell/punchi-window-state"
fi
if [[ ! -x "$backend" ]]; then
    backend="$project_root/../../lib/punchi-dock-quickshell/punchi-window-state"
fi
if [[ ! -x "$backend" ]]; then
    printf 'Build the KDE window backend first: cmake -S . -B %s && cmake --build %s\n' \
        "$build_dir" "$build_dir" >&2
    exit 1
fi
export QML_IMPORT_PATH="$qml_root${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
if [[ -z "${PUNCHI_TRANSLATIONS_DIR:-}" ]]; then
    if [[ -d "$build_dir/translations" ]]; then
        export PUNCHI_TRANSLATIONS_DIR="$build_dir/translations"
    elif [[ -d "$project_root/translations" ]]; then
        export PUNCHI_TRANSLATIONS_DIR="$project_root/translations"
    fi
fi
"$backend" --register
export PUNCHI_WINDOW_BACKEND="$backend"
exec qs --path "$project_root" --no-duplicate
