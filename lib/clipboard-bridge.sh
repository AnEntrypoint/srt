#!/usr/bin/env bash
set -u

host_display=$1
host_auth=$2
nested_display=$3
nested_auth=$4
interval=${CLIPBOARD_BRIDGE_INTERVAL:-0.7}
work=$(mktemp -d "${TMPDIR:-/tmp}/clipboard-bridge.XXXXXX")
trap 'rm -rf "$work"' EXIT

declare -A last=()
mime=""

fetch() {
  local display=$1 auth=$2 sel=$3 out=$4 targets
  mime=""
  targets=$(DISPLAY="$display" XAUTHORITY="$auth" timeout 2 xclip -o -selection "$sel" -t TARGETS 2>/dev/null) || true
  if printf '%s\n' "$targets" | grep -qx 'image/png'; then
    mime=image/png
  elif printf '%s\n' "$targets" | grep -qxE 'UTF8_STRING|text/plain;charset=utf-8|STRING'; then
    mime=UTF8_STRING
  else
    : > "$out"
    return 1
  fi
  DISPLAY="$display" XAUTHORITY="$auth" timeout 3 xclip -o -selection "$sel" -t "$mime" > "$out" 2>/dev/null || { : > "$out"; return 1; }
  [ -s "$out" ]
}

push() {
  local display=$1 auth=$2 sel=$3 file=$4 kind=$5
  DISPLAY="$display" XAUTHORITY="$auth" timeout 3 xclip -i -selection "$sel" -t "$kind" < "$file" >/dev/null 2>&1
}

hash_of() {
  md5sum "$1" | cut -d' ' -f1
}

sync_selection() {
  local sel=$1 hf hn hl kind
  local hostf="$work/host.$sel" nestf="$work/nested.$sel"
  fetch "$host_display" "$host_auth" "$sel" "$hostf"; local host_kind=$mime
  fetch "$nested_display" "$nested_auth" "$sel" "$nestf"; local nest_kind=$mime
  hf=""; hn=""
  [ -s "$hostf" ] && hf=$(hash_of "$hostf")
  [ -s "$nestf" ] && hn=$(hash_of "$nestf")
  hl=${last[$sel]-}
  if [ -z "$hf" ] && [ -z "$hn" ]; then
    return
  fi
  if [ "$hf" = "$hn" ]; then
    last[$sel]=$hf
  elif [ -n "$hf" ] && [ "$hf" != "$hl" ]; then
    push "$nested_display" "$nested_auth" "$sel" "$hostf" "$host_kind"
    last[$sel]=$hf
  elif [ -n "$hn" ] && [ "$hn" != "$hl" ]; then
    push "$host_display" "$host_auth" "$sel" "$nestf" "$nest_kind"
    last[$sel]=$hn
  fi
}

while :; do
  sync_selection clipboard
  sync_selection primary
  sleep "$interval"
done
