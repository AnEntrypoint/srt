# srt-desktop

A nested XFCE desktop on a private Xephyr display, with the whole session
wrapped by [Anthropic Sandbox Runtime](https://github.com/anthropics/sandbox-runtime)
(bubblewrap + network namespace on Linux).

Rendered write-up: <https://anentrypoint.github.io/srt/>

The session starts with the same home layout as a dev1-4 container: XDG
folders, `.claude`, `.claude-auth`, `.claude-state`, `.claude.json`, `.gm-tools`,
`.gmnew`, `.android`, `.config/gh`, and the same PATH and cache environment.
It uses `HOME=/config` and `/workspace` exactly like the containers do.

## Requirements

- `bubblewrap`, `socat`, `ripgrep`, `xauth`, `python3`
- `Xephyr`, `xfce4-session`, `xterm`, `xwd`, `netpbm` (screenshots)
- Node 22.12+, with `@anthropic-ai/sandbox-runtime` installed outside the
  writable project tree. The launcher prefers
  `/data/cache/srt-runtime/node_modules/.bin/srt` and falls back to this
  directory's `node_modules`.
- On Ubuntu 24.04+, `sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0`
  when the seccomp unix-socket filter is enabled. The desktop turns that filter
  off (X11 and D-Bus need unix sockets), so the sysctl is normally optional.

## Usage

```
bin/srt-desktop start
bin/srt-desktop status
bin/srt-desktop shell
bin/srt-desktop run -- xterm -e 'ls /config'
bin/srt-desktop run -- lib/chrome-inside.sh about:blank
bin/srt-desktop screenshot /tmp/desktop.png
bin/srt-desktop stop
```

Options: `--instance NAME`, `--display N`, `--size 1920x1080`,
`--allow-domains a.example,b.example`, `--dev-home dev1..dev4`,
`--no-dev-share`.

## Desktop shortcut

`desktop/srt-desktop.desktop` starts the session. Install it on the host
desktop and in the application menu with:

```
install -m 0755 desktop/srt-desktop.desktop ~/Desktop/srt-desktop.desktop
install -m 0755 desktop/srt-desktop.desktop ~/.local/share/applications/srt-desktop.desktop
```

## Layout

- Instances live in `/data/cache/srt-desktop/instances/<name>` (override with
  `SRT_DESKTOP_STATE_DIR`): `home`, `tmp`, `run`, `xauth`, generated
  `settings.json`, `log`, and `state.env`.
- On first start the instance home is copied from
  `/data/sandboxes/shared-home`, then given the standard XDG folders and the
  same dotfile links a dev1-4 container gets. The XFCE background uses the
  dev palette colour for the instance name.
- `/config` points at the session home and `/workspace` at `/data/workspace`,
  both created with `sudo -n ln -sfn`; `/config` is removed on stop.
- `--dev-home devN` uses `/data/sandboxes/devN/home` directly, so the sandbox
  and that container share one home. Do not run both at once.

## Sandbox

The session is one `srt` process, so XFCE, its D-Bus daemon, and every app
inherit the sandbox.

- Reads denied: host home (except the shared `.claude`), the host
  `$XDG_RUNTIME_DIR`, `/run/dbus`, and `/tmp` (only the nested X socket is
  bound back).
- Writes allowed: the session home and `tmp`/`run`, plus the dev caches the
  containers share: `/data/projects`, `/data/workspace`, `/data/sandboxes/dev*`,
  `/data/cache/{bin,node,npm-global,usrlocal,venvs,pyuser,go,cargo,rustup,uv,
  pip,pipx,huggingface,ms-playwright,torch*,claude-auth,claude-state,gm,...}`,
  and the host `~/.claude`.
- Protected: `/data/workspace/srt` and `/data/cache/srt-runtime` are
  `denyWrite`, so the sandbox cannot rewrite the launcher or its runtime.
- Network is open by default: the generated settings put `*` in
  `network.allowedDomains`, so any hostname is reachable through the srt proxy.
  The proxy still refuses hostnames that resolve to loopback, link-local,
  multicast, cloud-metadata endpoints, this host's own addresses, and the
  private ranges listed in `deniedResolvedAddresses`. An IP literal is never
  covered by `*`; `127.0.0.1:3001` to `:3004` are listed explicitly when dev
  sharing is on, so the dev container web desktops stay reachable.
  `--restricted-network` switches back to allowlist-only, and `--allow-domains`
  adds names in either mode.
- The `*` allow entry and the GPU binds are local additions to srt, applied
  by `lib/apply-srt-patches.mjs` to the runtime and the project copy at every
  start. It is why `allowedDomains` accepts `*`, why `*` does not match IP
  literals, and why `/dev/dri` and `/dev/kfd` appear inside the sandbox.
- `network.allowAllUnixSockets` is on because X11 and D-Bus are unix sockets
  and Linux `srt` cannot allowlist them by path. Docker's socket is therefore
  reachable, matching the dev machines; treat the sandbox as a dev environment,
  not as a boundary from trusted host services.

## GPU and WebGPU

The sandbox starts with `--dev /dev`, which hides the host's GPU nodes. The
runtime patch in `lib/apply-srt-patches.mjs` adds `--dev-bind /dev/dri /dev/dri`
and `--dev-bind /dev/kfd /dev/kfd` after `--dev`, so Vulkan and WebGPU see the
host GPU. Device access uses the host's per-user ACL on the render nodes, so no
supplementary `render` group mapping is needed.

Chrome runs through `lib/chrome-inside.sh`, which launches
`/opt/google/chrome/chrome` with `--enable-unsafe-webgpu
--enable-features=Vulkan --use-angle=vulkan --use-vulkan=native
--ignore-gpu-blocklist --disable-vulkan-surface`.

`--disable-vulkan-surface` matters: Xephyr has GLX (llvmpipe) but no DRI3, so
Mesa refuses Vulkan presentation ("No DRI3 support detected - required for
presentation"). With Vulkan presentation enabled, Chrome's Skia/SharedImage
context creation fails and the window is blank. Forcing an offscreen Vulkan
surface fixes compositing while WebGPU still uses the AMD RADV device:
`navigator.gpu.requestAdapter()` reports `vendor=amd arch=rdna-2`, and the
WebGPU "Hello Triangle" sample renders. `vulkaninfo --summary` inside the
sandbox reports the AMD Radeon 680M (RADV REMBRANDT).

## Chrome and the proxy

`srt` exposes its filtering proxy at `localhost:3128` and requires
`Proxy-Authorization: Basic ...` on every request. Chrome cannot prompt for
that without a dialog, and it ignores credentials in `--proxy-server`.

`lib/chrome-inside.sh` therefore starts `lib/proxy-auth-forwarder.py` on
`127.0.0.1:3129` inside the sandbox: a no-auth local proxy that parses the
sandboxed `HTTP_PROXY` URL, injects the Basic header, and relays both
`CONNECT` tunnels and plain HTTP. Chrome is launched with
`--proxy-server=http://127.0.0.1:3129 --proxy-bypass-list=<-loopback>` and its
proxy environment variables cleared. The sandbox's
`~/.local/share/applications/google-chrome.desktop` (and
`com.google.Chrome.desktop`) are rewritten to call this wrapper, so menu
launches take the same path.

Curl and other tools that honour `HTTP_PROXY` continue to use the
authenticated proxy directly.

## Screen locking

Screen locking is disabled for the sandboxed session: `xfce4-screensaver`'s
saver, idle activation, and lock are off, and the power manager does not lock
on suspend or sleep. A lock screen would otherwise authenticate through PAM
against the host account, which has no sandbox-specific password.

If a session is locked anyway (for example through a manual lock command),
unlock it over the session bus:

```
bin/srt-desktop run --instance test -- xfce4-screensaver-command -d
```

## Notes

- Chrome started by other tools inside the session goes through the host
  `gpu-chrome` wrapper, which adds `--disable-vulkan-surface` and
  `--disable-dev-shm-usage` when `SANDBOX_RUNTIME=1`, so agent-driven Chrome
  windows render instead of going blank on Xephyr.
- The session's D-Bus daemon uses a private config with AppArmor mediation
  disabled; libdbus otherwise fails on the read-only `/sys` inside the sandbox.
- Chrome runs through `lib/chrome-inside.sh` (adds `--no-sandbox` and
  `--disable-dev-shm-usage`; the nested server has no user namespaces to give
  it a sandbox).
- `srt` overrides `TMPDIR` inside the sandbox. The launcher re-exports a
  writable one, which Chrome's process singleton and GTK need.
- Screenshots use `xwd` plus `xwdtopnm | pnmtopng`; Pillow is the fallback.
