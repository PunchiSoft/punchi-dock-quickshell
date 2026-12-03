#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Distribution identity shared by the setup assistant and the launcher.
#
# The launcher does not load the setup libraries, but it still has to name the
# package that provides a missing QML module, so the os-release reading and the
# family mapping live here instead of inside setup-common.sh.

punchi_os_release_value() {
    local key="${1:?key is required}"
    local file="${PUNCHI_OS_RELEASE_FILE:-/etc/os-release}"
    local name=""
    local value=""
    [[ -r "$file" ]] || return 1
    while IFS='=' read -r name value; do
        [[ "$name" == "$key" ]] || continue
        value="${value%$'\r'}"
        value="${value#\"}"
        value="${value%\"}"
        value="${value#\'}"
        value="${value%\'}"
        printf '%s\n' "$value"
        return 0
    done < "$file"
    return 1
}

punchi_distro_id() {
    local value=""
    value="$(punchi_os_release_value ID || true)"
    printf '%s\n' "${value:-unknown}" | tr '[:upper:]' '[:lower:]'
}

punchi_distro_like() {
    local value=""
    value="$(punchi_os_release_value ID_LIKE || true)"
    printf '%s\n' "$value" | tr '[:upper:]' '[:lower:]'
}

punchi_distro_family() {
    local id="${1:-}"
    local like="${2:-}"
    case "$id" in
        *neon*|*debian*|*ubuntu*|*kubuntu*|*pop*|*mint*) printf '%s\n' debian ;;
        *arch*|*manjaro*|*endeavouros*|*garuda*|*artix*) printf '%s\n' arch ;;
        *fedora*|*rhel*|*nobara*|*centos*) printf '%s\n' fedora ;;
        *)
            case " $like " in
                *arch*) printf '%s\n' arch ;;
                *debian*|*ubuntu*) printf '%s\n' debian ;;
                *fedora*|*rhel*) printf '%s\n' fedora ;;
                *) printf '%s\n' unsupported ;;
            esac
            ;;
    esac
}

# The family of the running system, as every caller wants it.
punchi_current_distro_family() {
    punchi_distro_family "$(punchi_distro_id)" "$(punchi_distro_like)"
}
