# system/

Files for `/etc` and boot. Root owns `/etc`, so these are **copied** (never
symlinked) by `bin/boot-setup`, which backs up every file it replaces.

```sh
bin/boot-setup               # show what would change (read-only)
sudo bin/boot-setup --apply  # apply, back up, rebuild the UKI (mkinitcpio -P)
```

| File here | Goes to | What it does |
|---|---|---|
| `getty@tty1.service.d/login.conf.in` | `/etc/systemd/system/getty@tty1.service.d/override.conf` | tty1 shows only `Password:` for one user (`@USER@`), no autologin |
| `tty-login.in` | `/usr/local/lib/dot/tty-login` (755) | tty1 screen: header and `Password:` centered for the console size, then `exec login` |
| `issue.in` | `/etc/issue` | short Rose Pine login header for the other ttys |
| `kernel/cmdline.add` | appended to `/etc/kernel/cmdline` | quiet boot (failures still shown) and Rose Pine console colors |
| `hosts/<hostname>/cmdline.add` | appended after the above | per-machine hardware workarounds (laptop-pc: amdgpu PSR off) |
| `vconsole.font` | `FONT=` in `/etc/vconsole.conf` | console font, needs `terminus-font` |
| `boot/splash.bmp` (you add it) | `/etc/kernel/splash.bmp` + `--splash` in `/etc/mkinitcpio.d/linux.preset` | image systemd-stub shows before the kernel |

Make the splash from any image you may use (black background blends with the firmware screen):

```sh
magick samurai.png -resize 600x600 -background black -alpha remove -type truecolor BMP3:system/boot/splash.bmp
```

Undo one file: `sudo cp -a FILE.dot-backup-<stamp> FILE`, then `sudo mkinitcpio -P`
if it was the cmdline, font, or splash. `bin/tty-autologin` is the old helper for
passwordless tty1; `boot-setup` replaces its drop-in.
