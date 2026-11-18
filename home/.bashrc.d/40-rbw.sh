# shellcheck shell=bash
# rbw (Bitwarden CLI) has its own SSH agent: keys stay in the vault, never on disk.
# Active only once rbw is set up; until then the normal ssh-agent / key files are used.
# Check: rbw unlock && ssh-add -L   (lists the public keys from the vault)
if [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/rbw/config.json" && -n "${XDG_RUNTIME_DIR:-}" ]]; then
    export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/rbw/ssh-agent-socket"
fi
