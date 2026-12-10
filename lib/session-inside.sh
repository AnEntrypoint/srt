#!/usr/bin/env bash
set -uo pipefail

: "${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}"
export TMPDIR="$HOME/.cache/tmp"
export SANDBOX_RUNTIME=1
mkdir -p "$TMPDIR"
source "$(dirname -- "${BASH_SOURCE[0]}")/sandbox-proxy.sh"
sandbox_local_proxy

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

xfce4-session &
session_pid=$!

for _ in $(seq 1 100); do
  xfconf-query -c xfce4-screensaver -l >/dev/null 2>&1 && break
  sleep 0.1
done

xfconf-query -c xfce4-screensaver -p /saver/enabled -n -t bool -s false >/dev/null 2>&1 || true
xfconf-query -c xfce4-screensaver -p /saver/idle-activation/enabled -n -t bool -s false >/dev/null 2>&1 || true
xfconf-query -c xfce4-screensaver -p /lock/enabled -n -t bool -s false >/dev/null 2>&1 || true
xfconf-query -c xfce4-screensaver -p /lock/saver-activation/enabled -n -t bool -s false >/dev/null 2>&1 || true
xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lock-screen-suspend-hibernate -n -t bool -s false >/dev/null 2>&1 || true
xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lock-screen-sleep -n -t bool -s false >/dev/null 2>&1 || true
xfce4-screensaver-command -d >/dev/null 2>&1 || true

wait "$session_pid"
rc=$?

kill "$bus_pid" 2>/dev/null || true
wait "$bus_pid" 2>/dev/null || true
exit "$rc"
