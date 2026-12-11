#!/usr/bin/env bash

sandbox_local_proxy() {
  local upstream="${HTTPS_PROXY:-${https_proxy:-${HTTP_PROXY:-${http_proxy:-}}}}"
  [ -n "$upstream" ] || return 0
  local here port=3129 i
  here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
  if ! (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
    nohup python3 "$here/proxy-auth-forwarder.py" "$upstream" "$port" \
      >"${HOME}/.cache/proxy-forwarder.log" 2>&1 </dev/null &
    for i in $(seq 1 50); do
      (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null && break
      sleep 0.1
    done
  fi
  local url="http://127.0.0.1:$port"
  export HTTP_PROXY="$url" HTTPS_PROXY="$url" http_proxy="$url" https_proxy="$url"
  export ALL_PROXY="$url" all_proxy="$url"
}
