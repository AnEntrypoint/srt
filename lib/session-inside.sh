#!/usr/bin/env bash
set -uo pipefail

: "${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}"
export TMPDIR="$HOME/.cache/tmp"
mkdir -p "$TMPDIR"

bus="$XDG_RUNTIME_DIR/bus"
conf="$XDG_RUNTIME_DIR/session.conf"
sed 's|</busconfig>|  <apparmor mode="disabled"/>\n</busconfig>|' /usr/share/dbus-1/session.conf > "$conf"
rm -f "$bus"
dbus-daemon --config-file="$conf" --nofork --address="unix:path=$bus" >"$XDG_RUNTIME_DIR/dbus.log" 2>&1 &
bus_pid=$!
export DBUS_SESSION_BUS_ADDRESS="unix:path=$bus"

for _ in $(seq 1 200); do
  [ -S "$bus" ] && break
  if ! kill -0 "$bus_pid" 2>/dev/null; then
    cat "$XDG_RUNTIME_DIR/dbus.log" >&2
    exit 1
  fi
  sleep 0.05
done

xfce4-session
rc=$?

kill "$bus_pid" 2>/dev/null || true
wait "$bus_pid" 2>/dev/null || true
exit "$rc"
