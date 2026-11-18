#!/bin/bash

# Prints "idle total" CPU jiffies from the first line of /proc/stat.
read_cpu() {
  awk '/^cpu / { idle = $5 + $6; total = 0; for (i = 2; i <= NF; i++) total += $i; print idle, total; exit }' /proc/stat
}

format_memory() {
  awk '/^MemTotal:/ { total = $2 } /^MemAvailable:/ { available = $2 } END { used = total - available; printf "%.1f/%.1fG", used / 1048576, total / 1048576 }' /proc/meminfo
}

get_interface() {
  local_if=$(ip route | grep '^default' | awk '{print $5}' | head -n1)
  [ -z "$local_if" ] && local_if=$(ip link show | grep UP | awk -F: '{print $2}' | tr -d ' ' | grep -v 'lo' | head -n1)
  echo "$local_if"
}

read_bytes() {
  if [ -n "$1" ] && [ -f "/sys/class/net/$1/statistics/rx_bytes" ]; then
    rx=$(cat /sys/class/net/$1/statistics/rx_bytes)
    tx=$(cat /sys/class/net/$1/statistics/tx_bytes)
    echo "$rx $tx"
  else
    echo "0 0"
  fi
}

format_speed() {
  bytes=$1
  if [ "$bytes" -gt 1073741824 ]; then
    awk "BEGIN {printf \"%.1f GB/s\", $bytes / 1073741824}"
  elif [ "$bytes" -gt 1048576 ]; then
    awk "BEGIN {printf \"%.1f MB/s\", $bytes / 1048576}"
  elif [ "$bytes" -gt 1024 ]; then
    awk "BEGIN {printf \"%.1f KB/s\", $bytes / 1024}"
  else
    printf "%d B/s" "$bytes"
  fi
}

get_battery() {
  if [ -d /sys/class/power_supply/BAT0 ]; then
    cap=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null)
    echo "🔋 ${cap}%"
  else
    echo ""
  fi
}

# i3bar protocol header
printf '{"version":1}\n[\n'

while true; do
  # Text colors follow the active theme (bin/theme); fall back to Rose Pine main.
  . "$HOME/.config/theme/palette.sh" 2>/dev/null || { foam="#9ccfd8"; text="#e0def4"; rose="#ebbcba"; }
  memory=$(format_memory)
  INTERFACE=$(get_interface)
  read idle1 total1 < <(read_cpu)
  if [ -n "$INTERFACE" ] && [ -d "/sys/class/net/$INTERFACE" ]; then
    read rx1 tx1 < <(read_bytes "$INTERFACE")
    sleep 1
    read rx2 tx2 < <(read_bytes "$INTERFACE")
    rx_rate=$((rx2 - rx1))
    tx_rate=$((tx2 - tx1))
    net_text="↓ $(format_speed $rx_rate) ↑ $(format_speed $tx_rate) [$INTERFACE]"
  else
    net_text="⚠ No connection"
    sleep 1
  fi
  read idle2 total2 < <(read_cpu)
  dt=$((total2 - total1))
  if [ "$dt" -gt 0 ]; then cpu=$(( (100 * (dt - (idle2 - idle1))) / dt )); else cpu=0; fi

  bat=$(get_battery)
  datetime=$(date +'%H:%M:%S %d/%m/%Y')
  cpu_memory="| CPU ${cpu}% | RAM $memory |"
  # Idle mode from the power menu; shown only when it is not "normal".
  idle_mode=normal
  { read -r idle_mode idle_minutes < "${XDG_STATE_HOME:-$HOME/.local/state}/idle-mode/mode"; } 2>/dev/null || true
  if [ "$idle_mode" != normal ]; then
    cpu_memory="☕ ${idle_mode}${idle_minutes:+ ${idle_minutes}m} $cpu_memory"
  fi

  if [ -n "$bat" ]; then
    printf '[{"full_text": "%s", "color": "%s", "separator":false}, {"full_text": "%s", "color": "%s"}, {"full_text": "%s", "color": "%s"}, {"full_text": "%s", "color": "%s"}],\n' "$net_text" "$foam" "$cpu_memory" "$text" "$bat" "$rose" "$datetime" "$text"
  else
    printf '[{"full_text": "%s", "color": "%s", "separator":false}, {"full_text": "%s", "color": "%s", "separator":false}, {"full_text": "%s", "color": "%s"}],\n' "$net_text" "$foam" "$cpu_memory" "$text" "$datetime" "$text"
  fi
done
