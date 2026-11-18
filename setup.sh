#!/usr/bin/env bash
set -euo pipefail

dot_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/manifest.sh
source "$dot_dir/lib/manifest.sh"
home=${HOME:?HOME must be set}
host=$(hostnamectl hostname 2>/dev/null || cat /etc/hostname 2>/dev/null || echo unknown)
host_profiles="$dot_dir/hosts/$host/profiles"

usage() {
    cat <<EOF
Usage:
  setup.sh check                          read-only report: packages, links, services, home layout
  setup.sh link [--not-bare]              link home/ into \$HOME (asks before replacing anything)
  setup.sh setup [profile...] [--not-bare]
                                          install profile(s); without a profile, use hosts/$host/profiles
  setup.sh clean <profile>                propose removal of what setup added for that profile

Profiles: ${dot_profiles[*]}
  (desktop and server do not include base; list it too, as hosts/*/profiles does. Old names: sway = desktop, workstation = server)
setup and link refuse an already-configured home unless --not-bare is given.
EOF
}

# Old profile names keep working.
canonical_profile() {
    case "$1" in
        sway) echo desktop ;;
        workstation) echo server ;;
        *) echo "$1" ;;
    esac
}

is_profile() {
    local p
    for p in "${dot_profiles[@]}"; do [[ "$p" == "$1" ]] && return 0; done
    return 1
}

looks_configured() {
    [[ -L "$home/.bashrc" || -L "$home/.bash_profile" || -L "$home/.bashrc.d" ]] && return 0
    local item
    for item in alacritty sway nvim tmux; do
        [[ -e "${XDG_CONFIG_HOME:-$home/.config}/$item" ]] && return 0
    done
    [[ -e "$home/Scripts/bin/clipboard-history" ]]
}

check_state() {
    local p target link pkg manifest ledger
    # shellcheck disable=SC1091
    . /etc/os-release
    printf 'System: %s (host: %s)\n' "${PRETTY_NAME:-unknown}" "$host"
    if [[ -f "$host_profiles" ]]; then
        printf 'Host profiles (%s): %s\n' "${host_profiles#"$dot_dir"/}" "$(sed '/^[[:space:]]*\(#.*\)\?$/d' "$host_profiles" | tr '\n' ' ')"
    else
        printf 'Host profiles: none (create hosts/%s/profiles)\n' "$host"
    fi
    command -v pacman >/dev/null || { echo 'ERROR: pacman missing (Arch Linux required).'; return 1; }
    for p in "${dot_profiles[@]}"; do
        manifest="$dot_dir/packages/$p.txt"
        printf '\n%s packages:\n' "$p"
        while IFS= read -r pkg; do
            [[ -z "$pkg" || "$pkg" == \#* ]] && continue
            if pacman -Qq "$pkg" >/dev/null 2>&1; then printf '  installed: %s\n' "$pkg"
            elif [[ -f "$dot_dir/hosts/$host/packages.skip" ]] && sed 's/[[:space:]]*#.*//' "$dot_dir/hosts/$host/packages.skip" | grep -qxF -- "$pkg"; then
                printf '  skipped on this host: %s\n' "$pkg"
            else printf '  missing: %s\n' "$pkg"; fi
        done < "$manifest"
        ledger=${XDG_STATE_HOME:-$home/.local/state}/dot/profiles/$p.packages
        if [[ -f "$ledger" ]]; then printf '  ownership ledger: %s entries\n' "$(wc -l < "$ledger")"; else printf '  ownership ledger: none\n'; fi
    done
    printf '\nConfiguration links:\n'
    for target in "${dot_home_files[@]}"; do
        if [[ -L "$home/$target" && "$(readlink -f "$home/$target" 2>/dev/null || true)" == "$(readlink -f "$dot_dir/home/$target")" ]]; then
            printf '  linked: ~/%s\n' "$target"
        else
            printf '  not linked: ~/%s\n' "$target"
        fi
    done
    for target in "${dot_apps[@]}"; do
        link="${XDG_CONFIG_HOME:-$home/.config}/$target"
        if [[ -L "$link" && "$(readlink -f "$link" 2>/dev/null || true)" == "$(readlink -f "$dot_dir/home/.config/$target")" ]]; then printf '  linked: %s\n' "$link"; else printf '  not linked: %s\n' "$link"; fi
    done
    printf '\nServices:\n'
    for p in sshd firewalld caddy; do
        if systemctl is-enabled "$p" >/dev/null 2>&1; then printf '  enabled: %s\n' "$p"; else printf '  disabled/unknown: %s\n' "$p"; fi
    done
    printf '\nHome layout:\n'
    "$dot_dir/bin/organize-home" --check || true
}

# desktop/server have their own script; the rest only install packages.
run_profile() {
    if [[ -x "$dot_dir/lib/profile-$1.sh" ]]; then "$dot_dir/lib/profile-$1.sh" "$2"; else "$dot_dir/lib/profile-packages.sh" "$1" "$2"; fi
}

refuse_if_configured() {
    if looks_configured; then
        printf 'Existing home setup detected. Review it with "%s/setup.sh check".\n' "$dot_dir" >&2
        printf 'To continue on this non-bare home, rerun: %s/setup.sh %s --not-bare\n' "$dot_dir" "$1" >&2
        exit 2
    fi
}

(( $# )) || { usage >&2; exit 2; }
action=$1; shift
case "$action" in
    -h|--help|help) usage; exit 0 ;;
    check)
        (( $# == 0 )) || { usage >&2; exit 2; }
        check_state
        ;;
    link)
        allow_existing=0
        if (( $# )); then [[ $# == 1 && "$1" == --not-bare ]] || { usage >&2; exit 2; }; allow_existing=1; fi
        (( allow_existing )) || refuse_if_configured link
        "$dot_dir/lib/link-home.sh" --not-bare
        ;;
    setup)
        allow_existing=0
        profiles=()
        for arg in "$@"; do
            if [[ "$arg" == --not-bare ]]; then allow_existing=1; continue; fi
            p=$(canonical_profile "$arg")
            is_profile "$p" || { printf 'Unknown profile: %s\n' "$arg" >&2; usage >&2; exit 2; }
            profiles+=("$p")
        done
        if (( ${#profiles[@]} == 0 )); then
            [[ -f "$host_profiles" ]] || { printf 'No profile given and no %s\n' "$host_profiles" >&2; usage >&2; exit 2; }
            mapfile -t profiles < <(sed '/^[[:space:]]*\(#.*\)\?$/d' "$host_profiles")
            printf 'Using profiles for host %s: %s\n' "$host" "${profiles[*]}"
            for p in "${profiles[@]}"; do is_profile "$p" || { printf 'Unknown profile in %s: %s\n' "$host_profiles" "$p" >&2; exit 2; }; done
        fi
        (( allow_existing )) || refuse_if_configured "setup ${profiles[*]}"
        for p in "${profiles[@]}"; do run_profile "$p" install; done
        ;;
    clean)
        (( $# == 1 )) || { usage >&2; exit 2; }
        p=$(canonical_profile "$1")
        is_profile "$p" || { printf 'Unknown profile: %s\n' "$1" >&2; usage >&2; exit 2; }
        run_profile "$p" clean
        ;;
    *) usage >&2; exit 2 ;;
esac
