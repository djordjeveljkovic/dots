#!/bin/sh
# Report the age of this Arch install from pacman's first completed transaction.
log=/var/log/pacman.log

if [ ! -r "$log" ]; then
    printf 'install date unavailable (no readable pacman log)\n'
    exit 0
fi

installed=$(sed -n 's/^\[\([^]]*\)\] \[ALPM\] transaction started$/\1/p' "$log" | head -n 1)
if [ -z "$installed" ]; then
    printf 'install date unavailable (no transaction found)\n'
    exit 0
fi

install_day=${installed%%T*}
if ! install_epoch=$(date -d "$install_day" +%s 2>/dev/null); then
    printf 'install date unavailable (%s)\n' "$install_day"
    exit 0
fi
today_epoch=$(date +%s)
if [ "$install_epoch" -gt "$today_epoch" ]; then
    printf 'installed %s (system clock is earlier)\n' "$install_day"
    exit 0
fi

days=$(( (today_epoch - install_epoch) / 86400 ))
printf '%s days ago (%s)\n' "$days" "$install_day"
