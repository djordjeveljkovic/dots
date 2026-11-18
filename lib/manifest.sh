# shellcheck shell=bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
# What these dotfiles manage. Single list used by setup.sh, lib/link-home.sh and lib/common.sh.

# home/.config/<app>  ->  ~/.config/<app>
dot_apps=(alacritty fastfetch fontconfig fuzzel htop mako mise nvim sway swayimg swaylock theme tmux wiremix yazi)

# home/<file>  ->  ~/<file>
dot_home_files=(.bashrc .bashrc.d .inputrc .bash_profile)

# bin/<script>  ->  ~/Scripts/bin/<script>
dot_scripts=(clipboard-history type-email emoji-picker)

# packages/<profile>.txt. desktop and server have their own lib/profile-<name>.sh (links, services);
# the others only install packages (lib/profile-packages.sh).
dot_profiles=(base desktop laptop learn dev virt server)
