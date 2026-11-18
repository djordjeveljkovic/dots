#!/usr/bin/env bash
# Server profile (OpenSSH, Podman, optional firewalld + Caddy). Run through: ./setup.sh setup server
set -euo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
action=${1:-install}
record_service() {
    local unit=$1
    systemctl is-enabled "$unit" >/dev/null 2>&1 || printf '%s\n' "$unit" >> "$state_dir/server.services"
}
case "$action" in
    install)
        install_packages server "$dot_dir/packages/server.txt"
        if confirm 'Enable OpenSSH server (sshd) at boot?'; then
            record_service sshd.service
            sudo systemctl enable --now sshd
        fi
        if confirm 'Enable user lingering so rootless Podman Quadlet services can start at boot without login?'; then
            sudo loginctl enable-linger "$USER"
        fi
        if confirm 'Install and enable firewalld with SSH and web ingress rules? Review the active firewall first.'; then
            install_one_package server firewalld
            record_service firewalld.service
            sudo systemctl enable --now firewalld
            if ! sudo firewall-cmd --query-service=ssh >/dev/null; then printf 'ssh\n' >> "$state_dir/server.firewall"; fi
            sudo firewall-cmd --permanent --add-service=ssh
            if confirm 'Allow Caddy web traffic on TCP ports 80 and 443?'; then
                if ! sudo firewall-cmd --query-service=http >/dev/null; then printf 'http\n' >> "$state_dir/server.firewall"; fi
                if ! sudo firewall-cmd --query-service=https >/dev/null; then printf 'https\n' >> "$state_dir/server.firewall"; fi
                sudo firewall-cmd --permanent --add-service=http
                sudo firewall-cmd --permanent --add-service=https
                if confirm 'Also allow UDP 443 for HTTP/3?'; then
                    if ! sudo firewall-cmd --query-port=443/udp >/dev/null; then printf '443/udp\n' >> "$state_dir/server.firewall"; fi
                    sudo firewall-cmd --permanent --add-port=443/udp
                fi
            fi
            sudo firewall-cmd --reload
        fi
        if confirm 'Install and enable Caddy? Add a domain and backend to /etc/caddy/Caddyfile before serving a site.'; then
            install_one_package server caddy
            record_service caddy.service
            sudo systemctl enable --now caddy
        fi
        ;;
    clean)
        clean_packages server
        if [[ -f "$state_dir/server.firewall" ]]; then
            while IFS= read -r rule; do
                [[ -n "$rule" ]] || continue
                if confirm "Remove installer-added firewall rule '$rule'?"; then
                    if [[ "$rule" == */* ]]; then sudo firewall-cmd --permanent --remove-port="$rule"; else sudo firewall-cmd --permanent --remove-service="$rule"; fi
                fi
            done < "$state_dir/server.firewall"
            sudo firewall-cmd --reload
            rm -f -- "$state_dir/server.firewall"
        fi
        if [[ -f "$state_dir/server.services" ]]; then
            while IFS= read -r unit; do
                [[ -n "$unit" ]] || continue
                if confirm "Disable installer-enabled service '$unit'?"; then sudo systemctl disable --now "$unit"; fi
            done < "$state_dir/server.services"
            rm -f -- "$state_dir/server.services"
        fi
        ;;
    *) echo "Usage: ${0##*/} [install|clean]" >&2; exit 2 ;;
esac
