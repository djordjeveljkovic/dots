#!/bin/bash
# swaybar status line (i3bar protocol, pango markup), left to right:
#   [sleep mode]  network │ CPU  RAM │ [battery] │ time  date
# All text shares one muted color ($subtle); CPU/RAM/battery turn gold or red under load.
# Bash built-ins only: no awk/ip/grep/cat/date/sleep per tick, so the loop starts no processes.
# Icons are Nerd Font glyphs; the bar font in sway/config must be a Nerd Font.

# A pipe nothing ever writes to: "read -t 1" on it is a sleep without forking /usr/bin/sleep.
exec {sleep_fd}<> <(:)
nap() { read -r -t "$1" -u "$sleep_fd" _; }

i_down=$'\U000f0045' i_up=$'\U000f005d' i_offline=$'\U000f05aa' i_eth=$'\U000f0200' i_wifi=$'\U000f05a9'
i_cpu=$'\U000f035b' i_ram=$'\uefc5' i_bat=$'\U000f0079' i_idle=$'\U000f0176'

# x10 fixed-point helper: one_decimal VALUE DIVISOR -> REPLY="12.3" (rounded)
one_decimal() {
  local v=$((($1 * 10 + $2 / 2) / $2))
  printf -v REPLY '%d.%d' $((v / 10)) $((v % 10))
}

read_cpu() { # sets cpu_idle cpu_total from the first line of /proc/stat
  local _ user nice system idle iowait irq softirq steal
  read -r _ user nice system idle iowait irq softirq steal _ </proc/stat
  cpu_idle=$((idle + iowait))
  cpu_total=$((user + nice + system + idle + iowait + irq + softirq + steal))
}

read_memory() { # sets memory ("4.0G") and mem_pct
  local key value _ total=1 available=0
  while read -r key value _; do
    case $key in
    MemTotal:) total=$value ;;
    MemAvailable:)
      available=$value
      break
      ;;
    esac
  done </proc/meminfo
  mem_pct=$((100 * (total - available) / total))
  one_decimal $((total - available)) 1048576
  memory="${REPLY}G"
}

get_interface() { # default-route interface, else the first interface that is up
  local iface dest _ state
  INTERFACE=
  {
    read -r _
    while read -r iface dest _; do
      if [[ $dest == 00000000 ]]; then
        INTERFACE=$iface
        return
      fi
    done
  } </proc/net/route
  for iface in /sys/class/net/*; do
    [[ ${iface##*/} == lo ]] && continue
    read -r state <"$iface/operstate" 2>/dev/null
    if [[ $state == up ]]; then
      INTERFACE=${iface##*/}
      return
    fi
  done
}

format_speed() { # sets REPLY to a speed like "3.7K"
  local b=$1
  if ((b >= 1073741824)); then
    one_decimal "$b" 1073741824
    REPLY+="G"
  elif ((b >= 1048576)); then
    one_decimal "$b" 1048576
    REPLY+="M"
  elif ((b >= 1024)); then
    one_decimal "$b" 1024
    REPLY+="K"
  else
    REPLY="${b}B"
  fi
}

# Value color by load: normal, then gold above 70 %, red above 90 %.
level() {
  if (($1 >= 90)); then
    REPLY=$love
  elif (($1 >= 70)); then
    REPLY=$gold
  else
    REPLY=$2
  fi
}

# item ICON_COLOR ICON TEXT_COLOR TEXT -> REPLY: "icon value" (one space between them)
item() { REPLY="<span color='$1'>$2</span> <span color='$3'>$4</span>"; }

# group MARKUP -> appends one bar block; blocks are divided by the bar's separator line
group() {
  blocks+="${blocks:+,}{\"markup\":\"pango\",\"separator\":true,\"separator_block_width\":20,\"full_text\":\"$1\"}"
}

gap='  ' # space between items inside one group

printf '{"version":1}\n[\n'

state_file="${XDG_STATE_HOME:-$HOME/.local/state}/idle-mode/mode"

while true; do
  # Colors follow the active theme (bin/theme); fall back to Rose Pine main.
  . "$HOME/.config/theme/palette.sh" 2>/dev/null ||
    { text="#e0def4" subtle="#908caa" muted="#6e6a86" foam="#9ccfd8" iris="#c4a7e7" rose="#ebbcba" gold="#f6c177" love="#eb6f92" pine="#31748f"; }

  read_memory
  get_interface
  read_cpu
  idle1=$cpu_idle total1=$cpu_total
  net="/sys/class/net/$INTERFACE/statistics"
  if [[ -n $INTERFACE && -r $net/rx_bytes ]]; then
    read -r rx1 <"$net/rx_bytes"
    read -r tx1 <"$net/tx_bytes"
    nap 1
    read -r rx2 <"$net/rx_bytes"
    read -r tx2 <"$net/tx_bytes"
    online=1
  else
    online=0
    nap 1
  fi
  read_cpu
  dt=$((cpu_total - total1))
  if ((dt > 0)); then cpu=$(((100 * (dt - (cpu_idle - idle1))) / dt)); else cpu=0; fi

  blocks=

  # Sleep mode from the power menu; shown only when it is not "normal".
  idle_mode=normal idle_minutes=
  { read -r idle_mode idle_minutes <"$state_file"; } 2>/dev/null || true
  if [[ $idle_mode != normal ]]; then
    item "$gold" "$i_idle" "$subtle" "${idle_mode}${idle_minutes:+ ${idle_minutes}m}"
    group "$REPLY"
  fi

  # Network: download and upload
  if ((online)); then
    format_speed $((rx2 - rx1))
    item "$foam" "$i_down" "$subtle" "$REPLY"
    net_text=$REPLY
    format_speed $((tx2 - tx1))
    item "$foam" "$i_up" "$subtle" "$REPLY"
    net_text+="$gap$REPLY"
    [[ -d /sys/class/net/$INTERFACE/wireless ]] && i_net=$i_wifi || i_net=$i_eth
    group "<span color='$foam'>$i_net</span>  $net_text"
  else
    item "$love" "$i_offline" "$subtle" "offline"
    group "$REPLY"
  fi

  # System: CPU and RAM
  level "$cpu" "$subtle"
  item "$iris" "$i_cpu" "$REPLY" "$cpu%"
  sys_text=$REPLY
  level "$mem_pct" "$subtle"
  item "$iris" "$i_ram " "$REPLY" "$memory"  # extra space: the RAM glyph is wider than one cell
  group "$sys_text$gap$REPLY"

  # Battery (laptops)
  if [[ -r /sys/class/power_supply/BAT0/capacity ]] && read -r cap </sys/class/power_supply/BAT0/capacity; then
    level $((100 - cap)) "$subtle"
    item "$pine" "$i_bat" "$REPLY" "${cap}%"
    group "$REPLY"
  fi

  # Time and date (no icon): same muted text color as the rest of the bar
  printf -v clock '%(%H:%M:%S  %a %d %b)T' -1
  group "<span color='$subtle'>$clock</span>"

  printf '[%s],\n' "$blocks"
done
