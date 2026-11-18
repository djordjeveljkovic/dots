# Home configuration

This repository stores selected application configuration under `home/`, which
mirrors `$HOME`: `home/.config/sway/config` is linked to `~/.config/sway`. It
keeps the active mise tool pins, the settings maintained for Alacritty,
fontconfig, Fuzzel, htop, Mako, Neovim, Sway, Swayimg, tmux, and Yazi, and the
Bash files.

## Layout

```
setup.sh            the only entry point (check | link | setup | clean)
packages/           what each profile installs: one package per line, # comments
  base.txt            every machine: shell and CLI tools
  desktop.txt         sway desktop (old name: sway)
  learn.txt           search/help (plocate, tldr, navi) + network and security tools
  dev.txt             programming tools (runtimes come from mise)
  laptop.txt          power and battery
  virt.txt            QEMU/KVM + virt-manager (optional)
  server.txt          OpenSSH + Podman (old name: workstation)
  aur.txt             AUR packages, installed only after confirmation
hosts/<hostname>/   which profiles a machine gets (profiles: one per line)
home/               mirror of $HOME, linked into place (never copied)
bin/                scripts (on PATH through home/.bashrc.d/05-path.sh)
system/             files for /etc and boot, copied by bin/boot-setup (see system/README.md)
themes/<name>/      colors per app (rose-pine, rose-pine-dawn); ~/.config/theme is the active one
lib/                setup internals: manifest.sh (what is managed), common.sh,
                    link-home.sh, profile-<name>.sh
assets/  tests/
```

`lib/manifest.sh` is the single list of linked apps, home files, and scripts.
Add a new app config by creating `home/.config/<app>/` and adding `<app>` to
`dot_apps` there.

## Setup

```sh
./setup.sh check                  # read-only report
./setup.sh link                   # link home/ into $HOME
./setup.sh setup                  # profiles from hosts/$(hostnamectl hostname)/profiles
./setup.sh setup base desktop     # or name profiles explicitly
./setup.sh setup server
./setup.sh clean desktop
./setup.sh clean server
```

`link` asks before replacing existing targets and backs approved replacements up
under `${XDG_STATE_HOME:-$HOME/.local/state}/dot-backups.*`.

The desktop profile installs the desktop package list, mise tools, dotfiles,
and managed Sway assets. The server profile installs OpenSSH and Podman;
it offers optional firewalld and Caddy setup. Container services should use
rootless Podman with Quadlet. Caddy needs a domain and backend configuration
before it serves a public site. OpenSSH, firewalld rules, Caddy, and user
lingering require explicit confirmation.

If a home already has configuration, setup stops and prints a command ending
in `--not-bare`; inspect first with `./setup.sh check`. `check` is read-only.
`clean <profile>` only proposes removal of packages recorded as added by that
profile, asks before each package, config link, firewall rule, and service
change, and does not remove home folders or user files. Packages outside the
profile records are left installed.

The installers expect Arch Linux with `pacman`, network access, and
administrator access. They do not partition disks or install the OS, kernel,
firmware, microcode, or bootloader.

`packages/aur.txt` lists AUR packages. Review each one first, for example the
[anydesk-bin AUR page](https://aur.archlinux.org/packages/anydesk-bin); the
desktop profile installs them with paru only after you confirm. RustDesk is
excluded from the shared inventory.

Run `./bin/organize-home` to create the home folder layout, add GTK file
chooser bookmarks, and report visible entries outside the managed folder
boundaries. Use `./bin/organize-home --check` for a read-only report.

Interactive Bash settings and helpers are in `home/.bashrc.d/`. Machine-specific
trusted environment fragments can be placed in `~/.config/bash/env.d/*.sh`;
keep secrets out of this repository. Use `eza --tree` for a directory tree,
`bat <file>` for highlighted file output, and `ff` to pick a file with a `bat`
preview. `ls` remains an eza alias; `cat` remains the standard command.

`home/.inputrc` maps Up/Down to prefix-based history search: type the beginning of a
command and press Up to find the latest matching history entry.

The imported shell helpers include `compress`, `decompress`, image and video
conversion, and music playback/download commands. `iso2sd` writes an ISO to a
whole disk, while `format-drive` creates a GPT disk with one ext4 partition.
Both display and validate the target, reject mounted/system disks, and require
typing its full `/dev/...` path before writing. They never overwrite converted
outputs. Review commands and target devices carefully before use.

`home/.bash_profile` starts Sway after login only on tty1 and only when no graphical
session is active. It starts Sway through `uwsm` when installed, so Sway runs
in `session.slice` and apps launched from Sway (`uwsm app --`) each get their
own scope in `app.slice`; use `systemd-cgls --user-unit` or `systemd-cgtop` to
see memory per app. Without uwsm it falls back to plain `sway`. To separately enable passwordless tty1 login, run
`sudo ./bin/tty-autologin setup`; this removes the tty1 password prompt. Use
`sudo ./bin/tty-autologin remove` to remove the helper's managed drop-in.
Ordinary `./setup.sh setup` does not enable autologin.

## Out-of-memory handling

After logging in through uwsm, run `sudo ./bin/oomd-setup setup` to enable
systemd-oomd with Fedora-style defaults: inside the user session it kills the
app scope under the most pressure once memory pressure stays above 50% for
20s, and system-wide it kills the largest swap user once swap is 90% full. It
refuses to run while Sway still lives in a login session scope, since killing
that would end the desktop. Check it with `oomctl` and
`journalctl -u systemd-oomd`. `sudo ./bin/oomd-setup remove` removes its
managed drop-ins and disables the service. Do not also run earlyoom.

## tmux

`home/.config/tmux/tmux.conf` keeps default keys plus a Rosé Pine status bar,
splits in the current directory, and Claude/Codex status bubbles; see
`home/.config/tmux/CHEATSHEET.md`. `./setup.sh link` clones tmux-resurrect and
tmux-continuum at pinned commits into the ignored `home/.config/tmux/plugins/`.

## Clipboard history

`Mod+Shift+V` opens a centered Alacritty window with recent clipboard entries
on the left and the selected entry's full text or static image on the right.
Type to fuzzy-search cliphist's snippets. With an empty query, entries stay
newest first. Navigate with arrows, Ctrl-J/K, or Ctrl-N/P; Enter copies the
original bytes and Escape cancels without changing the clipboard.

F3 switches between recent and pinned history. F5 pins a recent entry or
unpins a pinned entry. Both reload within the same picker and retain the query,
including when there are no matches. F4 toggles a larger preview panel; use
Shift-Up/Down to scroll long text. Images use ueberzugpp's Wayland renderer,
started only for the first highlighted image. Only highlighted entries are
decoded, with private caches removed on exit; opening never converts the whole
history. The renderer follows its terminal when switching workspaces.

`./setup.sh link` links `bin/clipboard-history` to
`~/Scripts/bin/clipboard-history`, backing up any old script alongside other
configuration backups. Reload Sway after installation (`Mod+Shift+C`).
`clipboard-history show`, `watch-text`, and `watch-image` remain available.
The watcher locks, 1000-entry recent retention, default cliphist database, and
`${XDG_DATA_HOME:-$HOME/.local/share}/cliphist/pinned.db` are preserved.
The shortcut consumes the press, uses physical key codes across configured
layouts, and disables auto-repeat launches.

The picker uses the declared packages `alacritty`, `fzf`, `cliphist`,
`wl-clipboard`, `ueberzugpp`, and `jq`, plus Arch's base `file` and `flock`
utilities. No custom build is needed. `./setup.sh check` checks its executable
link, dependencies, Bash syntax, and ShellCheck when installed.

For a desktop check, try the shortcut in all three configured keyboard layouts,
hold it, and vary the release order; no V should enter the previous app or the
search field. Check query retention across F3/F5, image-to-text and empty-result
transitions, F4, resizing, workspace changes, and Escape. Verify copying against
original files with `cmp`, including trailing newlines, whitespace, Unicode,
and PNG bytes. Time cold and warm opening separately from preview rendering;
the target is usable results within 200 ms on the target machine. Closing should
leave no extra picker, preview, or renderer processes or temporary directories.

## Local database containers

Create only the instances you need, using a distinct name for each one:

```sh
./bin/db-containers create mariadb shop
./bin/db-containers create postgres api 5433
./bin/db-containers create mariadb another-shop 3307
```

Each instance has its own container, persistent Podman volume, and randomly
generated credentials file under `~/.config/dot/db-containers/` (mode 600).
Keep the credentials file: the database volume retains its original password.
MariaDB and MySQL have separate `app` and `root` passwords. When you omit the
host port, Podman chooses an available port and the script prints it. Explicit
ports and automatic ports bind to localhost only, not the LAN. Applications
connect to `127.0.0.1:<printed-port>` with database and username `app`; the
create command prints the `app` password and saves it as `APP_PASSWORD` in that
instance's credentials file.

Use `./bin/db-containers list` to see instances, then
`./bin/db-containers stop shop`, `start shop`, or `status shop` to manage one.
`all` is optional for lifecycle commands; setup never starts every database.
`remove shop` removes its container while preserving its data volume and
credentials. Recreating that same name with the same database type reuses them.

For a browser interface that supports both databases, run
`./bin/db-containers tool adminer` once and open
<http://127.0.0.1:8080>. Choose the engine and use server `dot-db-shop` (replace
`shop` with your instance name), database/user `app`, and the `APP_PASSWORD`
from that instance's credentials file.
For a MariaDB or MySQL instance, you can instead run
`./bin/db-containers tool phpmyadmin shop` and open
<http://127.0.0.1:8080>; use a different **web host port** if Adminer is
already using it. The optional port on `tool phpmyadmin` selects the browser
interface's host port, not the MariaDB port. Set MariaDB's host port when you
create it, for example `./bin/db-containers create mariadb shop 3306`.
Both tools bind to localhost only.

For PostgreSQL, run `./bin/db-containers tool pgadmin api` (replace `api` with
the instance name) and open <http://127.0.0.1:5050>. pgAdmin is preconfigured
with that instance's server name, database `app`, and user `app`; enter the
database password printed by `create` when pgAdmin prompts. The pgAdmin web
login is `admin@localhost`; its generated password is saved in
`~/.config/dot/db-containers/pgadmin/<name>/password`. Each instance gets a
separate pgAdmin container and persistent Podman data volume. The optional port selects the
pgAdmin web port, for example `tool pgadmin api 5051`.

The interactive shell adds `~/.dot/bin` to `PATH`. Its `lazydocker` command
points at Podman's Docker-compatible socket; start it once with
`systemctl --user enable --now podman.socket` if that socket is not active.

Run `./bin/script-manage-mariadb` for an interactive MariaDB workflow to
create or list MariaDB containers and register an existing MariaDB container
in an existing PHPMyAdmin container. New containers use the shared
`dot-databases` network and a Podman secret for the root password. Registered
PHPMyAdmin server configs are saved under
`~/.config/dot/db-containers/phpmyadmin/` so they can be copied into a
replacement PHPMyAdmin container.

Host terminal clients can connect with `psql -h 127.0.0.1 -p <port> -U app app`
or `mariadb -h 127.0.0.1 -P <port> -u app -p app`.

## Desktop helpers

| Command | What it does |
|---|---|
| `theme toggle` / `theme set NAME` / `theme list` | switch sway, bar, alacritty, mako, fuzzel, tmux, swaylock and GTK between Rose Pine and Rose Pine Dawn |
| `idle-mode normal \| awake \| screen-only \| suspend-after N \| lid off\|on \| status` | idle and sleep behaviour; also in the power menu (`$mod+Escape` → Sleep mode) |
| `boot-setup` / `sudo boot-setup --apply` | tty1 password-only login, Rose Pine console, quiet boot, splash (see `system/README.md`) |

`$mod+Shift+b` shows or hides the bar. The bar shows the idle mode when it is not `normal`.
