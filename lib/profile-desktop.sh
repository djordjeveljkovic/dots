#!/usr/bin/env bash
# Desktop (sway) profile. Run through: ./setup.sh setup desktop | ./setup.sh clean desktop
set -euo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
action=${1:-install}
aur_list="$dot_dir/packages/aur.txt"
aur_ledger="$state_dir/desktop.aur"
mapfile -t aur_packages < <(sed '/^[[:space:]]*\(#.*\)\?$/d' "$aur_list")

case "$action" in
    install)
        install_packages desktop "$dot_dir/packages/desktop.txt"
        if command -v mise >/dev/null 2>&1; then (cd "$dot_dir" && mise install); fi
        "$dot_dir/lib/link-home.sh" --not-bare
        if ((${#aur_packages[@]})); then
            if command -v paru >/dev/null 2>&1 && confirm "Install AUR packages from packages/aur.txt with paru (${aur_packages[*]})?"; then
                paru -S --needed "${aur_packages[@]}"
                printf '%s\n' "${aur_packages[@]}" > "$aur_ledger"
            elif ! command -v paru >/dev/null 2>&1; then
                printf 'AUR packages skipped: install paru to install: %s\n' "${aur_packages[*]}"
            fi
        fi
        if confirm 'Create missing home folders and GTK bookmarks? This does not move or delete files.'; then
            "$dot_dir/bin/organize-home" --setup
        fi
        ;;
    clean)
        clean_dot_links
        if [[ -f "$aur_ledger" ]] && command -v paru >/dev/null 2>&1; then
            mapfile -t added < "$aur_ledger"
            if ((${#added[@]})) && confirm "Remove installer-added AUR packages (${added[*]})?"; then
                paru -R "${added[@]}"
                rm -f -- "$aur_ledger"
            fi
        fi
        clean_packages desktop
        ;;
    *) echo "Usage: ${0##*/} [install|clean]" >&2; exit 2 ;;
esac
