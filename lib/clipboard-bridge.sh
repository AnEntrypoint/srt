#!/usr/bin/env bash
set -u

host_display=$1
host_auth=$2
nested_display=$3
nested_auth=$4
interval=${CLIPBOARD_BRIDGE_INTERVAL:-0.7}

declare -A last=()

read_sel() {
  DISPLAY="$1" XAUTHORITY="$2" timeout 2 xclip -o -selection "$3" 2>/dev/null
}

write_sel() {
  printf '%s' "$3" | DISPLAY="$1" XAUTHORITY="$2" timeout 2 xclip -i -selection "$4" >/dev/null 2>&1
}

sync_selection() {
  local sel=$1 host nested
  host=$(read_sel "$host_display" "$host_auth" "$sel")
  nested=$(read_sel "$nested_display" "$nested_auth" "$sel")
  if [ "$host" = "$nested" ]; then
    last[$sel]=$host
  elif [ "$host" != "${last[$sel]-}" ] && [ -n "$host" ]; then
    write_sel "$nested_display" "$nested_auth" "$host" "$sel"
    last[$sel]=$host
  elif [ "$nested" != "${last[$sel]-}" ] && [ -n "$nested" ]; then
    write_sel "$host_display" "$host_auth" "$nested" "$sel"
    last[$sel]=$nested
  fi
}

while :; do
  sync_selection clipboard
  sync_selection primary
  sleep "$interval"
done
