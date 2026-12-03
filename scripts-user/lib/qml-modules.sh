#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# KDE QML modules the shell imports, and the package that provides each one.
#
# A package can be installed while its module is missing from the import path
# (a partial upgrade, a container, a different Qt prefix), so the launcher and
# the dependency report check the module directory instead of trusting the
# package name alone. A missing module is what Quickshell reports as
# `module "org.kde.x" is not installed`, which says nothing to an end user.

punchi_qml_import_dirs() {
    local probe=""
    local directory=""
    local -a directories=()
    if [[ -n "${PUNCHI_QML_IMPORT_DIRS:-}" ]]; then
        IFS=':' read -r -a directories <<<"${PUNCHI_QML_IMPORT_DIRS}"
        printf '%s\n' "${directories[@]}"
        return 0
    fi
    # The Qt prefix that built Quickshell is the one that resolves the import.
    for probe in qtpaths6 qtpaths; do
        command -v "$probe" >/dev/null 2>&1 || continue
        directory="$("$probe" --query QT_INSTALL_QML 2>/dev/null || true)"
        if [[ -n "$directory" ]]; then
            printf '%s\n' "$directory"
        fi
        break
    done
    printf '%s\n' \
        /usr/lib/qt6/qml \
        /usr/lib64/qt6/qml \
        /usr/lib/x86_64-linux-gnu/qt6/qml \
        /usr/lib/aarch64-linux-gnu/qt6/qml
}

# Modules the project imports directly. Transitive Qt dependencies stay the
# distributing package's responsibility.

# Without these the shell cannot draw a surface at all.
punchi_required_qml_modules() {
    printf '%s\n' \
        org.kde.kirigami \
        org.kde.kirigamiaddons.components \
        org.kde.ksvg \
        org.kde.desktop
}

# These load through a LazyLoader, so a missing module costs its surface and
# not the whole configuration: the dock still starts.
punchi_optional_qml_modules() {
    printf '%s\n' org.kde.kworkspace
}

punchi_all_qml_modules() {
    punchi_required_qml_modules
    punchi_optional_qml_modules
}

punchi_qml_module_present() {
    local module="${1:?module is required}"
    local relative="${module//./\/}"
    local directory=""
    while IFS= read -r directory; do
        [[ -n "$directory" ]] || continue
        if [[ -f "$directory/$relative/qmldir" ]]; then
            return 0
        fi
    done < <(punchi_qml_import_dirs)
    return 1
}

punchi_missing_qml_modules() {
    local module=""
    while IFS= read -r module; do
        [[ -n "$module" ]] || continue
        if ! punchi_qml_module_present "$module"; then
            printf '%s\n' "$module"
        fi
    done < <(punchi_all_qml_modules)
}

punchi_missing_required_qml_modules() {
    local module=""
    while IFS= read -r module; do
        [[ -n "$module" ]] || continue
        if ! punchi_qml_module_present "$module"; then
            printf '%s\n' "$module"
        fi
    done < <(punchi_required_qml_modules)
}

punchi_missing_optional_qml_modules() {
    local module=""
    while IFS= read -r module; do
        [[ -n "$module" ]] || continue
        if ! punchi_qml_module_present "$module"; then
            printf '%s\n' "$module"
        fi
    done < <(punchi_optional_qml_modules)
}

# module|Fedora|Debian|Arch
punchi_qml_module_table() {
    printf '%s\n' \
        'org.kde.kirigami|kf6-kirigami|qml6-module-org-kde-kirigami|kirigami' \
        'org.kde.kirigamiaddons.components|kf6-kirigami-addons|qml6-module-org-kde-kirigamiaddons-components|kirigami-addons' \
        'org.kde.ksvg|kf6-ksvg|qml6-module-org-kde-ksvg|ksvg' \
        'org.kde.desktop|kf6-qqc2-desktop-style|qml6-module-org-kde-desktop|qqc2-desktop-style' \
        'org.kde.kworkspace|plasma-workspace|plasma-workspace|plasma-workspace'
}

punchi_qml_module_package() {
    local module="${1:?module is required}"
    local family="${2:-unsupported}"
    local entry=""
    local entry_module=""
    local fedora=""
    local debian=""
    local arch=""
    while IFS='|' read -r entry_module fedora debian arch; do
        [[ "$entry_module" == "$module" ]] || continue
        case "$family" in
            fedora) printf '%s\n' "$fedora" ;;
            debian) printf '%s\n' "$debian" ;;
            arch) printf '%s\n' "$arch" ;;
            *) return 1 ;;
        esac
        return 0
    done < <(punchi_qml_module_table)
    return 1
}

punchi_qml_module_install_hint() {
    local module="${1:?module is required}"
    local family="${2:-unsupported}"
    local package=""
    package="$(punchi_qml_module_package "$module" "$family")" || return 1
    case "$family" in
        fedora) printf 'sudo dnf install %s\n' "$package" ;;
        debian) printf 'sudo apt-get install %s\n' "$package" ;;
        arch) printf 'sudo pacman -S --needed %s\n' "$package" ;;
        *) return 1 ;;
    esac
}

# The approved startup notice: one block per missing module, in the same
# vocabulary as the launcher's other refusals. Returns non-zero when every
# module is present, so callers can use it as the condition.
punchi_missing_qml_module_notice_text() {
    local family="${1:-unsupported}"
    local module=""
    local package=""
    local hint=""
    local count=0
    local -a blocks=()
    while IFS= read -r module; do
        [[ -n "$module" ]] || continue
        count=$(( count + 1 ))
        package="$(punchi_qml_module_package "$module" "$family" || true)"
        hint="$(punchi_qml_module_install_hint "$module" "$family" || true)"
        blocks+=("$(printf '  Module:  %s\n  Package: %s\n  Install: %s' \
            "$module" \
            "${package:-look it up with your package manager}" \
            "${hint:-install the package with your distribution package manager}")")
    done < <(punchi_missing_required_qml_modules)
    (( count > 0 )) || return 1
    if (( count == 1 )); then
        printf '%s\n\n' 'Punchi Dock Quickshell cannot start: a required KDE QML module is missing.'
    else
        printf '%s\n\n' 'Punchi Dock Quickshell cannot start: required KDE QML modules are missing.'
    fi
    printf '%s\n\n' "${blocks[@]}"
    printf '%s\n' 'Run this launcher again afterwards.'
}

# A missing optional module costs one surface, so the launcher warns and keeps
# going instead of refusing to start.
punchi_optional_qml_module_warning_text() {
    local family="${1:-unsupported}"
    local module=""
    local hint=""
    local -a lines=()
    while IFS= read -r module; do
        [[ -n "$module" ]] || continue
        hint="$(punchi_qml_module_install_hint "$module" "$family" || true)"
        lines+=("Warning: $module is missing; the controls it provides stay disabled.")
        if [[ -n "$hint" ]]; then
            lines+=("Install it with: $hint")
        fi
    done < <(punchi_missing_optional_qml_modules)
    (( ${#lines[@]} > 0 )) || return 1
    printf '%s\n' "${lines[@]}"
}
