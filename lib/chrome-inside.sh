#!/usr/bin/env bash
set -uo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
proxy="${HTTP_PROXY:-${http_proxy:-}}"
data_dir="${HOME}/.config/srt-desktop-chrome-${SRT_INSTANCE:-main}"
export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/radeon_icd.json}"
export LIBVA_DRIVER_NAME="${LIBVA_DRIVER_NAME:-radeonsi}"
flags=(--no-sandbox --disable-dev-shm-usage "--user-data-dir=$data_dir"
  --enable-unsafe-webgpu --enable-features=Vulkan --use-angle=vulkan
  --use-vulkan=native --ignore-gpu-blocklist --disable-vulkan-surface
  --no-first-run --no-default-browser-check --disable-session-crashed-bubble)
proxy_port=3129

probe() { timeout 1 bash -c "exec 3<>/dev/tcp/127.0.0.1/$proxy_port" 2>/dev/null; }

if [ -n "$proxy" ]; then
  if ! probe; then
    nohup python3 "$HERE/proxy-auth-forwarder.py" "$proxy" "$proxy_port" >"${HOME}/.cache/proxy-forwarder.log" 2>&1 &
    for _ in $(seq 1 50); do
      probe && break
      sleep 0.1
    done
  fi
  exec env -u HTTP_PROXY -u HTTPS_PROXY -u ALL_PROXY -u http_proxy -u https_proxy -u all_proxy -u NO_PROXY -u no_proxy \
    /opt/google/chrome/chrome "${flags[@]}" \
    --proxy-server="http://127.0.0.1:$proxy_port" \
    --proxy-bypass-list="<-loopback>" \
    "$@"
fi

exec /opt/google/chrome/chrome "${flags[@]}" "$@"
