#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Resolve local branches for the interactive setup menu.

punchi_run_from_branch() {
    local branch="${1:?branch is required}"
    local action="${2:?action is required}"
    shift 2
    local ref="refs/heads/$branch"
    local branch_root=""
    local checked_out=""
    local common_git_dir=""
    local branch_git_dir=""

    if ! command -v git >/dev/null 2>&1; then
        punchi_error 'Git is required to select a local branch.'
        return 1
    fi
    if ! git -C "$punchi_project_root" show-ref --verify --quiet -- "$ref"; then
        punchi_error "Local branch unavailable: $branch"
        return 1
    fi

    # The sentinel keeps command substitution from stripping any newline
    # that is part of the path instead of just Git's record terminator.
    if ! branch_root="$(git -C "$punchi_project_root" for-each-ref \
        --format='%(worktreepath)' -- "$ref" && printf '.')"; then
        return 1
    fi
    branch_root="${branch_root%$'\n.'}"
    if [[ -z "$branch_root" ]]; then
        local prompt="Create a worktree for $branch? [y/N]: "
        if [[ "${punchi_menu_language:-en}" == es ]]; then
            prompt="¿Crear un árbol de trabajo para $branch? [s/N] "
        fi
        punchi_confirm "$prompt" n || return 0
        branch_root="$(mktemp -d -- "${punchi_project_root}-worktree.XXXXXX")" || return 1
        if ! git -C "$punchi_project_root" worktree add -- "$branch_root" "$branch"; then
            rmdir -- "$branch_root" 2>/dev/null || true
            return 1
        fi
    fi

    # The runtime instance record uses one line for the source path.
    if [[ "$branch_root" != /* || "$branch_root" =~ [[:cntrl:]] ]] \
        || [[ ! -e "$branch_root/.git" ]] \
        || ! common_git_dir="$(git -C "$punchi_project_root" rev-parse --path-format=absolute --git-common-dir)" \
        || ! branch_git_dir="$(git -C "$branch_root" rev-parse --path-format=absolute --git-common-dir)" \
        || [[ "$branch_git_dir" != "$common_git_dir" ]] \
        || ! checked_out="$(git -C "$branch_root" symbolic-ref --quiet HEAD)" \
        || [[ "$checked_out" != "$ref" ]]; then
        punchi_error "The worktree for $branch is unavailable."
        return 1
    fi
    punchi_info "Source ($branch): $branch_root"

    # Each worktree owns its build. Keep an explicit override when the action
    # still targets the same checkout.
    if [[ "$branch_root" != "$punchi_project_root" ]]; then
        local PUNCHI_BUILD_DIR=""
        export PUNCHI_BUILD_DIR
        local punchi_project_root="$branch_root"
    fi
    "$action" "$@"
}

punchi_run_from_main() {
    local action="${1:?action is required}"
    if [[ ! -e "$punchi_project_root/.git" ]]; then
        # Source archives have no branch metadata.
        "$action"
        return
    fi
    punchi_run_from_branch main "$action"
}

punchi_choose_trial_branch() {
    local refs=""
    if [[ ! -e "$punchi_project_root/.git" ]] \
        || ! refs="$(git -C "$punchi_project_root" for-each-ref \
            --sort=refname --format='%(refname:lstrip=2)' refs/heads/)"; then
        punchi_error 'Local branch selection requires a Git checkout.'
        punchi_pause
        return 1
    fi
    local branch=""
    local choice=""
    local index=""
    local -a branches=([1]=main)
    while IFS= read -r branch; do
        if [[ -n "$branch" && "$branch" != main ]]; then
            branches+=("$branch")
        fi
    done <<< "$refs"

    printf '\n'
    for index in "${!branches[@]}"; do
        printf '  [%s] %s\n' "$index" "${branches[index]}"
    done
    if [[ "$punchi_menu_language" == es ]]; then
        printf '  [0] Volver\n\nSelecciona una rama [0-%s]: ' "${#branches[@]}"
    else
        printf '  [0] Back\n\nSelect a branch [0-%s]: ' "${#branches[@]}"
    fi
    read -r choice || return 0
    [[ "$choice" != 0 ]] || return 2
    for index in "${!branches[@]}"; do
        if [[ "$choice" == "$index" ]]; then
            punchi_run_from_branch "${branches[index]}" punchi_action_try replace-installed || true
            punchi_pause
            return 0
        fi
    done
    punchi_error 'Invalid branch selection.'
    punchi_pause
    return 1
}

punchi_trial_menu() {
    local choice=""
    while true; do
        printf '\n'
        if [[ "$punchi_menu_language" == es ]]; then
            printf '%s\n' '  [1] Probar' '  [2] Probar rama' '  [0] Volver'
            printf '\n%s' 'Selecciona una opción [0-2]: '
        else
            printf '%s\n' '  [1] Try' '  [2] Try a branch' '  [0] Back'
            printf '\n%s' 'Select an option [0-2]: '
        fi
        read -r choice || return 0
        case "$choice" in
            0) return 0 ;;
            1)
                punchi_action_try || true
                punchi_pause
                return 0
                ;;
            2)
                local status=0
                punchi_choose_trial_branch || status=$?
                # Back from the branch picker returns to this menu.
                (( status == 2 )) || return "$status"
                ;;
            *) punchi_error 'Invalid trial selection.' ;;
        esac
    done
}
