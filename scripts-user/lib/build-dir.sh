#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# One build tree per distribution, grouped under a single `build/` directory, so
# testing several systems keeps its objects, caches and generated QML metadata
# apart, keeps the checkout ordered, and a stale cache can never be reused by the
# wrong one.
#
# Shared by the setup assistant, the start script and the restore script, which
# run without loading the rest of the setup libraries.

punchi_build_root() {
    local root="${punchi_project_root:-${project_root:-}}"
    if [[ -z "$root" ]]; then
        root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
    fi
    printf '%s\n' "$root"
}

# Lowercased distribution ID, or an empty string when it cannot be read.
punchi_build_distro_id() {
    local file="${PUNCHI_OS_RELEASE_FILE:-/etc/os-release}"
    local name=""
    local value=""
    [[ -r "$file" ]] || return 1
    while IFS='=' read -r name value; do
        [[ "$name" == "ID" ]] || continue
        value="${value%$'\r'}"
        value="${value#\"}"
        value="${value%\"}"
        value="${value#\'}"
        value="${value%\'}"
        value="${value,,}"
        [[ -n "$value" && "$value" =~ ^[a-z0-9._-]+$ ]] || return 1
        printf '%s\n' "$value"
        return 0
    done < "$file"
    return 1
}

# The tree a build writes to: `build/build-<distribution ID>` inside the shared
# `build/` directory. PUNCHI_BUILD_DIR is an explicit override; the setup
# assistant validates it before it is used and removed.
punchi_build_dir() {
    local root=""
    local distro=""
    root="$(punchi_build_root)"
    if [[ -n "${PUNCHI_BUILD_DIR:-}" ]]; then
        printf '%s\n' "$PUNCHI_BUILD_DIR"
        return 0
    fi
    if distro="$(punchi_build_distro_id)"; then
        printf '%s/build/build-%s\n' "$root" "$distro"
        return 0
    fi
    printf '%s/build/build\n' "$root"
}

# A build tree may only be removed when its cache was written for this checkout.
# `PUNCHI_BUILD_DIR` can point outside `build/`, so the path alone is not proof
# of ownership: a cache that names another source tree must survive a stale-tool
# cleanup. The cache belongs to the project when CMake recorded exactly this
# source directory, the cache is a regular file and the path is not a symlink.
punchi_build_cache_owned_by_project() {
    local dir="${1:-}"
    local root=""
    local recorded=""
    local resolved_recorded=""
    local resolved_root=""
    [[ -n "$dir" && -d "$dir" ]] || return 1
    [[ -f "$dir/CMakeCache.txt" && ! -L "$dir/CMakeCache.txt" ]] || return 1
    root="$(punchi_build_root)"
    [[ -n "$root" ]] || return 1
    recorded="$(sed -n -E 's/^CMAKE_HOME_DIRECTORY:INTERNAL=(.*)$/\1/p' \
        "$dir/CMakeCache.txt" 2>/dev/null | head -n 1)"
    [[ -n "$recorded" ]] || return 1
    resolved_recorded="$(realpath -m -- "$recorded" 2>/dev/null || true)"
    resolved_root="$(realpath -m -- "$root" 2>/dev/null || true)"
    [[ -n "$resolved_recorded" && "$resolved_recorded" == "$resolved_root" ]]
}

# A removal is safe when the directory is inside this checkout's own `build/`
# tree, or when its cache names this checkout. A path outside both never proves
# project ownership, even when a caller put it in PUNCHI_BUILD_DIR.
punchi_build_output_owned_by_project() {
    local dir="${1:-}"
    local root=""
    local resolved_dir=""
    local resolved_build=""
    [[ -n "$dir" && -d "$dir" ]] || return 1
    punchi_build_cache_owned_by_project "$dir" && return 0
    root="$(punchi_build_root)"
    [[ -n "$root" ]] || return 1
    resolved_dir="$(realpath -m -- "$dir" 2>/dev/null || true)"
    resolved_build="$(realpath -m -- "$root/build" 2>/dev/null || true)"
    [[ -n "$resolved_dir" && -n "$resolved_build" ]] || return 1
    [[ "$resolved_dir" == "$resolved_build" \
        || "$resolved_dir" == "$resolved_build"/* ]]
}

punchi_build_artifacts_ready() {
    local dir="${1:-}"
    [[ -n "$dir" ]] || dir="$(punchi_build_dir)"
    [[ -f "$dir/qml/Punchi/Kde/libpunchikdeplugin.so" \
        && -f "$dir/libpunchikde.so" \
        && -x "$dir/punchi-window-state" ]]
}

# Every complete tree a run or an install may use, most specific first: the
# distribution tree, the generic `build/dev` tree written by `cmake --preset dev`,
# and the flat trees written before the trees were grouped under `build/`.
punchi_build_dir_candidates() {
    local root=""
    local distro=""
    root="$(punchi_build_root)"
    punchi_build_dir
    printf '%s\n' "$root/build/dev"
    if distro="$(punchi_build_distro_id)"; then
        printf '%s\n' "$root/build-$distro"
    fi
    printf '%s\n' "$root/build"
}

# A complete tree to run or install from. A `build/` directory that only holds the
# per-distribution trees carries no artifacts of its own and is skipped here.
punchi_build_dir_existing() {
    local dir=""
    while IFS= read -r dir; do
        if punchi_build_artifacts_ready "$dir"; then
            printf '%s\n' "$dir"
            return 0
        fi
    done < <(punchi_build_dir_candidates)
    return 1
}
