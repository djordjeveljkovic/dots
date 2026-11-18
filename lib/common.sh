#!/usr/bin/env bash
set -euo pipefail

dot_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=lib/manifest.sh
source "$dot_dir/lib/manifest.sh"
home=${HOME:?HOME must be set}
state_dir=${XDG_STATE_HOME:-$home/.local/state}/dot/profiles
mkdir -p -- "$state_dir"

confirm() {
    local prompt=$1 answer
    [[ -t 0 ]] || { printf 'Skipping (non-interactive): %s\n' "$prompt"; return 1; }
    read -r -p "$prompt [y/N] " answer
    [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]]
}

install_packages() {
    local profile=$1 manifest=$2 pkg prior installed
    prior="$state_dir/$profile.packages.before"
    installed="$state_dir/$profile.packages"
    command -v pacman >/dev/null || { echo 'This installer requires Arch Linux and pacman.' >&2; return 1; }
    pacman -Qq 2>/dev/null | sort -u > "$prior"
    mapfile -t packages < <(sed '/^[[:space:]]*\(#.*\)\?$/d' "$manifest")
    # hosts/<hostname>/packages.skip: packages this machine never gets from a profile (one per line)
    local host skip_file
    host=$(hostnamectl hostname 2>/dev/null || cat /etc/hostname 2>/dev/null || echo unknown)
    skip_file="$dot_dir/hosts/$host/packages.skip"
    if [[ -f "$skip_file" ]]; then
        mapfile -t packages < <(printf '%s\n' "${packages[@]}" | grep -vxF -f <(sed '/^[[:space:]]*\(#.*\)\?$/d; s/[[:space:]]*#.*//' "$skip_file") || true)
        printf 'Skipping for %s (hosts/%s/packages.skip): %s\n' "$host" "$host" "$(sed '/^[[:space:]]*\(#.*\)\?$/d; s/[[:space:]]*#.*//' "$skip_file" | tr '\n' ' ')"
    fi
    ((${#packages[@]})) || return 0
    sudo pacman -S --needed "${packages[@]}"
    touch "$installed"
    for pkg in "${packages[@]}"; do
        if ! grep -Fxq -- "$pkg" "$prior" && pacman -Qq "$pkg" >/dev/null 2>&1; then
            printf '%s\n' "$pkg" >> "$installed"
        fi
    done
    sort -u -o "$installed" "$installed"
    rm -f -- "$prior"
}

install_one_package() {
    local profile=$1 pkg=$2 tmp
    tmp=$(mktemp)
    printf '%s\n' "$pkg" > "$tmp"
    install_packages "$profile" "$tmp"
    rm -f -- "$tmp"
}

clean_dot_links() {
    local target source item
    for item in "${dot_home_files[@]}"; do
        target="$home/$item"
        source="$dot_dir/home/$item"
        [[ -L "$target" && "$(readlink -f -- "$target" 2>/dev/null || true)" == "$(readlink -f -- "$source" 2>/dev/null || true)" ]] || continue
        if confirm "Remove managed config link '$target'?"; then rm -- "$target"; fi
    done
    for item in "${dot_apps[@]}"; do
        target="$home/.config/$item"
        [[ -L "$target" && "$(readlink -f -- "$target" 2>/dev/null || true)" == "$(readlink -f -- "$dot_dir/home/.config/$item")" ]] || continue
        if confirm "Remove managed config link '$target'?"; then rm -- "$target"; fi
    done
    for target in "${dot_scripts[@]/#/$home/Scripts/bin/}" "$home/Scripts/share/emoji-picker/emoji-test.txt"; do
        source="$dot_dir/bin/${target##*/}"
        [[ "$target" == *'/share/'* ]] && source="$dot_dir/assets/emoji-test.txt"
        [[ -L "$target" && "$(readlink -f -- "$target" 2>/dev/null || true)" == "$source" ]] || continue
        if confirm "Remove managed asset link '$target'?"; then rm -- "$target"; fi
    done
}

clean_packages() {
    local profile=$1 installed pkg tmp
    installed="$state_dir/$profile.packages"
    [[ -f "$installed" ]] || { printf 'No package ownership record for %s. No packages proposed for removal.\n' "$profile"; return 0; }
    mapfile -t packages < "$installed"
    for pkg in "${packages[@]}"; do
        [[ -n "$pkg" ]] || continue
        if confirm "Remove installer-added package '$pkg'?"; then
            sudo pacman -R -- "$pkg"
            tmp=$(mktemp)
            grep -Fvx -- "$pkg" "$installed" > "$tmp" || true
            mv -- "$tmp" "$installed"
        fi
    done
    [[ -s "$installed" ]] || rm -f -- "$installed"
}
