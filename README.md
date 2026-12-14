# srt-desktop

A nested XFCE desktop on a private Xephyr display, with the whole session
wrapped by [Anthropic Sandbox Runtime](https://github.com/anthropics/sandbox-runtime)
(bubblewrap plus a network namespace on Linux).

Rendered write-up: <https://anentrypoint.github.io/srt/>

The session has the home layout the dev1-4 containers used to have: XDG
folders, `.claude`, `.claude-auth`, `.claude-state`, `.claude.json`, `.gm-tools`,
`.gmnew`, `.android`, `.config/gh`, and the same PATH and cache environment.
It uses `HOME=/config` and `/workspace`. The dev containers themselves have been
removed; their shared caches and the `~/.claude` share remain.

## Requirements

- `bubblewrap`, `socat`, `ripgrep`, `xauth`, `python3`
- `Xephyr`, `xfce4-session`, `xterm`, `xwd`, `netpbm` (screenshots), `xclip` (clipboard bridge)
- A PipeWire or PulseAudio server on the host, exposing `/run/user/<uid>/pulse/native`
  and `pipewire-0`, for sound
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
bin/srt-desktop screenshot /tmp/desktop.png
bin/srt-desktop stop
```

Options: `--instance NAME`, `--display N`, `--size 1920x1080`,
`--allow-domains a.example,b.example`, `--direct-network`, `--proxied-network`
(the default), `--restricted-network`, `--dev-home dev1..dev4`, `--no-dev-share`.

The network mode is saved in `state.env` when the instance starts, and `run` reads
it from there, so commands run through `run` see the same network as the session.
A start without a mode option or `SRT_DESKTOP_DIRECT_NETWORK` uses the instance's default
from `config/instances.conf` (`desk1 direct`; every other instance is proxied). Passing an
option or the variable overrides it for that start.

## Several desktops

Up to four desktops can run at once: `desk1` to `desk4`, each started or stopped
from its own icon (`desktop/srt-desktop-N.desktop`, which runs
`bin/srt-toggle deskN`). They share one home, `/data/cache/srt-desktop/home`
(`SRT_DESKTOP_HOME` overrides it), seeded from `shared-home` once, and
`/config` points at it. Each desktop has its own display, X cookie, D-Bus,
clipboard bridge, network mode and Chrome profile (`~/.config/srt-desktop-chrome-<instance>`),
so the desktops don't hand windows to each other. `/config` is removed only when
the last desktop stops. Settings that XFCE keeps in the shared home are shared too.

## ArtCraft suite

The ArtCraft suite (13 apps: cadcraft, deckcraft, designcraft, effectcraft, figcraft,
filmcraft, gridcraft, lightcraft, pdfcraft, photocraft, soundcraft, vectorcraft,
wordcraft) lives in `/data/workspace/ac`, which every desktop and the host can read.
`bin/artcraft-install` (idempotent) does the following:

- links each app and `<app>-cli` into `/data/cache/bin`, which is on the PATH of the
  host and of the sandbox;
- writes the desktop entries (`ai.storyteller.<app>.desktop`) with absolute `Exec=` and
  `Icon=` paths to the host's `~/Desktop` and app menu, and to the shared desktop
  home's `Desktop` and app menu, so every srt desktop shows them;
- registers each app's headless `<app>-cli mcp` server, with `gm` and `hyperagent` from
  `config/mcp.extra.json`, in the Claude Code user config of the host home and the shared
  desktop home (`bin/user-mcp-sync`), so every agent on the machine, sandboxed or not, gets
  them. It removes `/etc/claude-code/managed-mcp.json`: Claude Code gives that file exclusive
  control of MCP servers, which also drops every claude.ai connector (Google Drive, Gmail).

Re-run the installer after updating the suite.

## Workspaces and size

`deskN` opens on host workspace N (desk1 on workspace 1, desk4 on workspace 4) and is
maximized. Its size defaults to the host work area (the screen minus the panel), so the
maximized window fills the screen. `--size` overrides it. Xephyr runs with `-resizeable`,
without which the window manager refuses to maximize it. Placement uses `wmctrl`.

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
- `config/instances.conf` sets each instance's default network mode.
- `config/instances.conf` lines: `<instance> direct|proxied|nat [index]`. Defaults: `desk1` direct (bevy and the wlp4s0 work), `desk2`, `desk3` and `desk4` nat, `nat1` nat. Nothing needs to be passed on start.
- Logs in `log/`: `session.log` (XFCE), `xephyr.log`, and `clipboard.log` (the bridge).
- On first start the instance home is copied from
  `/data/sandboxes/shared-home`, then given the standard XDG folders and the
  same dotfile links a dev container had. The XFCE background uses the dev
  palette colour for the instance name.
- `/config` points at the session home and `/workspace` at `/data/workspace`,
  both created with `sudo -n ln -sfn`; `/config` is removed on stop.
- `--dev-home devN` points at `/data/sandboxes/devN/home`. Those homes were
  cleared when the containers were removed, so the option now gives an empty home.

## Sandbox

The session is one `srt` process, so XFCE, its D-Bus daemon, and every app
inherit the sandbox.

- Reads denied: host home (except the shared `.claude`) and `/tmp` (only the
  nested X socket is bound back). The host PipeWire and Pulse sockets are
  re-allowed for audio. The host runtime directory and `/run/dbus` are readable:
  removing them left the desktop working, and removing `/tmp` breaks the session
  manager (ICE sockets), so `/tmp` stays denied.
- Writes allowed: the session home and `tmp`/`run`, plus the shared caches:
  `/data/projects`, `/data/workspace`, `/data/sandboxes/dev*` (creds only now),
  `/data/cache/{bin,node,npm-global,usrlocal,venvs,pyuser,go,cargo,rustup,uv,
  pip,pipx,huggingface,ms-playwright,torch*,claude-auth,claude-state,gm,...}`,
  and the host `~/.claude`.
- `network.allowAllUnixSockets` is on because X11, D-Bus and PipeWire are unix
  sockets and Linux `srt` cannot allowlist them by path. Docker's socket is
  therefore reachable; treat the sandbox as a dev environment, not as a boundary
  from trusted host services.

## Network modes

Three modes, chosen per instance:

- **Proxied (default).** `--unshare-net` gives the sandbox its own network
  namespace, and all traffic goes through the srt filtering proxy. The proxy
  allows hostnames (the generated settings put `*` in `network.allowedDomains`)
  and refuses hostnames that resolve to loopback, link-local, multicast,
  cloud-metadata endpoints, this host's own addresses, and the ranges in
  `deniedResolvedAddresses`. IP literals are never covered by `*`;
  `127.0.0.1:3001` to `:3004` are listed explicitly when dev sharing is on.
- **Direct (`--direct-network`).** No network namespace and no proxy: the
  sandbox shares the host network, so `wlp4s0` and the LAN are visible. Nothing
  filters traffic in this mode. `lib/apply-srt-patches.mjs` makes srt skip its
  network restriction and proxy when `SRT_DIRECT_NETWORK=1`.
- **Restricted (`--restricted-network`).** Proxied, with the allowlist only
  (`--allow-domains` adds names).
- **NAT (`nat` in `config/instances.conf`).** The instance runs in its own network
  namespace `srt-<instance>`, joined to the host by a veth pair on `10.200.<N>.0/30`
  (`<N>` is the third column). The host masquerades that subnet out through `wlp4s0`.
  The namespace has no LAN route and can't reach host services or other NAT
  subnets, and nothing can connect in. The launcher starts the instance inside the
  namespace (`sudo -n ip netns exec` plus `setpriv` to drop to the user), and
  `sudo -n bin/srt-nat apply` builds the namespaces, veths and nftables rules from
  `config/instances.conf` before each start. Rules are regenerated on every apply,
  so they survive a reboot once the instance starts again.

The srt copy is patched locally (`lib/apply-srt-patches.mjs`, idempotent, applied
at every start to the runtime and the project copy): `*` accepted in
`allowedDomains`, GPU device binds, the direct-mode switch, and the proxy's
resolver guard, which prefers IPv4 because this host's IPv6 is unreachable.

## Proxy forwarder

srt's proxy needs `Proxy-Authorization: Basic ...`, and Chrome cannot send that
without a dialog, so the session runs `lib/proxy-auth-forwarder.py` on
`127.0.0.1:3129` inside the sandbox. It is started by `lib/sandbox-proxy.sh`,
which is sourced by `lib/session-inside.sh` and by `bin/srt-desktop run`.

- The session and `run` commands get `HTTP_PROXY`, `HTTPS_PROXY` and the lower-case
  forms set to `http://127.0.0.1:3129`, which needs no credentials. curl, gh and
  other tools use it directly.
- Loopback targets (`localhost`, `127.0.0.1`, `::1`, `*.localhost`) are connected
  to directly inside the sandbox instead of going upstream, which srt would
  refuse.
- An upstream dial is retried up to four times when the proxy answers 502 or
  closes early.
- Direct mode sets no proxy variables at all.

## GPU and WebGPU

The sandbox starts with `--dev /dev`, which hides the host's GPU nodes. The
runtime patch adds `--dev-bind` for `/dev/dri`, `/dev/kfd`, and the NVIDIA nodes
(`/dev/nvidiactl`, `/dev/nvidia-uvm`, `/dev/nvidia-uvm-tools`,
`/dev/nvidia-modeset`, `/dev/nvidia0`, `/dev/nvidia1`, `/dev/nvidia-caps`) when
they exist. Device access uses the host's per-user ACL on the render nodes.

- AMD: Vulkan and WebGPU use the Radeon 680M through the default ICD in
  `lib/dev-env.sh`. `navigator.gpu.requestAdapter()` reports `vendor=amd arch=rdna-2`.
- NVIDIA: `nvidia-smi` reports the RTX 3060 Laptop GPU. Vulkan sees it when a
  process sets `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json`.

Chrome is launched through `lib/gpu-chrome`, which `/data/cache/bin/gpu-chrome` links to. The
session exports `SANDBOX_RUNTIME=1`, and the wrapper then adds `--no-sandbox`
(the nested server has no user namespaces for Chrome's sandbox),
`--disable-vulkan-surface` and `--disable-dev-shm-usage`, plus the proxy flags
when `HTTP_PROXY` is the forwarder.

`--disable-vulkan-surface` matters: Xephyr has GLX (llvmpipe) but no DRI3, so
Mesa refuses Vulkan presentation ("No DRI3 support detected - required for
presentation"). With Vulkan presentation enabled, Chrome's Skia/SharedImage
context creation fails and the window renders grey or blank. Offscreen Vulkan
fixes compositing while WebGPU still uses the GPU.

`lib/chrome-inside.sh` is the menu Chrome entry point. The sandbox's
`~/.local/share/applications/google-chrome.desktop` (and
`com.google.Chrome.desktop`) call it, and it adds `--no-sandbox`,
`--disable-vulkan-surface` and `--proxy-server=http://127.0.0.1:3129` with
`--proxy-bypass-list=<-loopback>`.

## Clipboard

`lib/clipboard-bridge.sh` runs on the host, outside the sandbox. It polls the
host display (`:0`) and the nested display about every 0.7 seconds and copies
text and PNG images between the CLIPBOARD and PRIMARY selections. It compares content hashes, so it copies images byte for byte. It starts with the instance
and stops with it. Text and PNG images are bridged; other formats are not.

## Audio

The sandbox reaches the host's PipeWire server through the re-allowed
`/run/user/<uid>/pipewire-0` and `pulse/native` sockets. The session and `run`
set `PULSE_SERVER=unix:/run/user/<uid>/pulse/native` and
`PIPEWIRE_RUNTIME_DIR`, so `wpctl`, `pw-play` and Chrome's audio output use the
host's default sink.

## GitHub CLI

The session's `gh` is run through `lib/shim/gh`, which is first on `PATH`. The
shim rewrites a `localhost` proxy host to `127.0.0.1` before running
`/usr/bin/gh`, because the sandbox's `/etc/hosts` is empty and the static Go
binary cannot resolve `localhost`. The login comes from the seeded
`~/.config/gh/hosts.yml`, which matches the dev containers' token.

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

- The session's D-Bus daemon uses a private config with AppArmor mediation
  disabled; libdbus otherwise fails on the read-only `/sys` inside the sandbox.
- `srt` overrides `TMPDIR` inside the sandbox. The launcher re-exports a
  writable one, which Chrome's process singleton and GTK need.
- Screenshots use `xwd` plus `xwdtopnm | pnmtopng`.
