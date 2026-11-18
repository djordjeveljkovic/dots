#!/usr/bin/env bash
# Package-only profiles (base, learn, dev, laptop, virt): install or clean packages/<profile>.txt.
# Run through: ./setup.sh setup <profile> | ./setup.sh clean <profile>
set -euo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
profile=${1:?profile name}
action=${2:-install}
manifest="$dot_dir/packages/$profile.txt"
[[ -f "$manifest" ]] || { echo "Missing $manifest" >&2; exit 1; }
case "$action" in
    install) install_packages "$profile" "$manifest" ;;
    clean) clean_packages "$profile" ;;
    *) echo "Usage: ${0##*/} <profile> [install|clean]" >&2; exit 2 ;;
esac
