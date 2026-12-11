#!/usr/bin/env bash
set -uo pipefail

data_dir="${HOME}/.config/srt-desktop-chromium-${SRT_INSTANCE:-main}"
exec /data/cache/bin/chromium \
  --no-sandbox --disable-dev-shm-usage \
  "--user-data-dir=$data_dir" \
  --no-first-run --no-default-browser-check \
  "$@"
