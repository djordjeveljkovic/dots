#!/usr/bin/env bash
# Links home/ into $HOME. Run through: ./setup.sh link [--not-bare]
set -euo pipefail

allow_existing=0
if (( $# == 1 )) && [[ "$1" == --not-bare ]]; then allow_existing=1
elif (( $# != 0 )); then printf 'Usage: %s [--not-bare]\n' "${0##*/}" >&2; exit 2
fi

dot_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=lib/manifest.sh
source "$dot_dir/lib/manifest.sh"
config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
state_home=${XDG_STATE_HOME:-"$HOME/.local/state"}
apps=("${dot_apps[@]}")
home_files=("${dot_home_files[@]}")
backup_root=''

if (( allow_existing == 0 )) && { [[ -L "$HOME/.bashrc" || -L "$HOME/.bash_profile" || -L "$HOME/.bashrc.d" || -e "$HOME/.config/sway" ]]; }; then
    printf 'Existing home setup detected. Review it with "%s/setup.sh check".\n' "$dot_dir" >&2
    printf 'To link into this non-bare home, rerun: %s/setup.sh link --not-bare\n' "$dot_dir" >&2
    exit 2
fi

confirm() {
    local answer
    [[ -t 0 ]] || { printf 'Skipping existing target (non-interactive): %s\n' "$1"; return 1; }
    read -r -p "Replace $1? Existing content will be backed up. [y/N] " answer
    [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]]
}

backup_target() {
    local target=$1 backup_name=$2
    if [[ -z "$backup_root" ]]; then
        mkdir -p -- "$state_home"
        backup_root=$(mktemp -d "$state_home/dot-backups.XXXXXX")
    fi
    mv -- "$target" "$backup_root/$backup_name"
    printf 'Backed up %s to %s\n' "$target" "$backup_root/$backup_name"
}

mkdir -p -- "$config_home"

# Active theme (not tracked by git). New machines start with Rose Pine; switch with bin/theme.
[[ -e "$dot_dir/home/.config/theme" ]] || ln -s ../../themes/rose-pine "$dot_dir/home/.config/theme"

for app in "${apps[@]}"; do
    source_dir="$dot_dir/home/.config/$app"
    target="$config_home/$app"

    if [[ ! -d "$source_dir" ]]; then
        printf 'Missing config source: %s\n' "$source_dir" >&2
        exit 1
    fi

    if [[ -L "$target" ]] && [[ "$(readlink -f -- "$target" 2>/dev/null || true)" == "$(readlink -f -- "$source_dir")" ]]; then
        continue
    fi

    if [[ -e "$target" || -L "$target" ]]; then
        confirm "$target" || continue
        backup_target "$target" "$app"
    fi

    ln -s -- "$source_dir" "$target"
    printf 'Linked %s -> %s\n' "$target" "$source_dir"
done

for item in "${home_files[@]}"; do
    source_path="$dot_dir/home/$item"
    target="$HOME/$item"
    if [[ ! -e "$source_path" && ! -L "$source_path" ]]; then
        printf 'Missing home config source: %s\n' "$source_path" >&2
        exit 1
    fi
    if [[ -L "$target" && "$(readlink -f -- "$target" 2>/dev/null || true)" == "$(readlink -f -- "$source_path")" ]]; then
        continue
    fi
    if [[ -e "$target" || -L "$target" ]]; then
        confirm "$target" || continue
        backup_target "$target" "$item"
    fi
    ln -s -- "$source_path" "$target"
    printf 'Linked %s -> %s\n' "$target" "$source_path"
done

scripts=("${dot_scripts[@]}")
mkdir -p -- "$HOME/Scripts/bin"
for script in "${scripts[@]}"; do
    source_path="$dot_dir/bin/$script"
    target="$HOME/Scripts/bin/$script"
    [[ -x "$source_path" ]] || { printf 'Missing executable: %s\n' "$source_path" >&2; exit 1; }
    if [[ -L "$target" && "$(readlink -f -- "$target" 2>/dev/null || true)" == "$source_path" ]]; then
        continue
    fi
    if [[ -e "$target" || -L "$target" ]]; then
        confirm "$target" || continue
        backup_target "$target" "Scripts-bin-$script"
    fi
    ln -s -- "$source_path" "$target"
    printf 'Linked %s -> %s\n' "$target" "$source_path"
done

emoji_data="$HOME/Scripts/share/emoji-picker/emoji-test.txt"
emoji_source="$dot_dir/assets/emoji-test.txt"
mkdir -p -- "$(dirname -- "$emoji_data")"
if [[ -L "$emoji_data" && "$(readlink -f -- "$emoji_data" 2>/dev/null || true)" == "$emoji_source" ]]; then :
elif [[ -e "$emoji_data" || -L "$emoji_data" ]]; then
    if confirm "$emoji_data"; then
        backup_target "$emoji_data" Scripts-share-emoji-test.txt
        ln -s -- "$emoji_source" "$emoji_data"
    fi
else ln -s -- "$emoji_source" "$emoji_data"; fi

# Machine-specific sway settings: hosts/<hostname>/sway.conf -> ~/.config/sway-host/host.conf
host=$(hostnamectl hostname 2>/dev/null || cat /etc/hostname 2>/dev/null || echo unknown)
host_sway="$dot_dir/hosts/$host/sway.conf"
host_sway_target="$config_home/sway-host/host.conf"
if [[ -f "$host_sway" ]]; then
    mkdir -p -- "$config_home/sway-host"
    if [[ -L "$host_sway_target" && "$(readlink -f -- "$host_sway_target" 2>/dev/null || true)" == "$host_sway" ]]; then :
    elif [[ -e "$host_sway_target" || -L "$host_sway_target" ]]; then
        if confirm "$host_sway_target"; then
            backup_target "$host_sway_target" sway-host.conf
            ln -s -- "$host_sway" "$host_sway_target"
        fi
    else
        ln -s -- "$host_sway" "$host_sway_target"
        printf 'Linked %s -> %s\n' "$host_sway_target" "$host_sway"
    fi
fi

# tmux plugins are pinned clones, not tracked in this repository.
tmux_plugins=(
    "tmux-resurrect https://github.com/tmux-plugins/tmux-resurrect cff343cf9e81983d3da0c8562b01616f12e8d548"
    "tmux-continuum https://github.com/tmux-plugins/tmux-continuum 0698e8f4b17d6454c71bf5212895ec055c578da0"
)
for entry in "${tmux_plugins[@]}"; do
    read -r name url rev <<< "$entry"
    target="$dot_dir/home/.config/tmux/plugins/$name"
    [[ -d "$target/.git" ]] && continue
    git clone --quiet -- "$url" "$target"
    git -C "$target" checkout --quiet "$rev"
    printf 'Cloned tmux plugin %s at %s\n' "$name" "${rev:0:7}"
done

if [[ -n "$backup_root" ]]; then
    printf 'Config backups: %s\n' "$backup_root"
fi
