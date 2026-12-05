DEV_PATH=""
for _d in \
  /data/cache/usrlocal/bin \
  /data/cache/usrlocal/usr/bin \
  /data/cache/platform-tools \
  /data/cache/venvs/ml/bin \
  /data/cache/bin \
  /data/cache/google-cloud-sdk/bin \
  /data/cache/npm-global/bin \
  /usr/local/go/bin \
  /data/cache/cargo/bin \
  /data/cache/node/current/bin \
  /usr/local/sbin /usr/local/bin /usr/sbin /usr/bin /sbin /bin; do
  [ -d "$_d" ] && DEV_PATH="${DEV_PATH:+$DEV_PATH:}$_d"
done
unset _d
DEV_ENV=(
  "RUSTUP_HOME=/data/cache/rustup"
  "CARGO_HOME=/data/cache/cargo"
  "GOPATH=/data/projects/go"
  "GOCACHE=/data/cache/go-build"
  "GOMODCACHE=/data/cache/go-mod"
  "UV_CACHE_DIR=/data/cache/uv"
  "UV_PYTHON_INSTALL_DIR=/data/cache/uv/python"
  "UV_TOOL_DIR=/data/cache/uv/tools"
  "UV_TOOL_BIN_DIR=/data/cache/bin"
  "NPM_CONFIG_CACHE=/data/cache/npm"
  "NPM_CONFIG_PREFIX=/data/cache/npm-global"
  "NPM_CONFIG_GLOBALCONFIG=/data/cache/npm-global/etc/npmrc"
  "PLAYWRIGHT_BROWSERS_PATH=/data/cache/ms-playwright"
  "VIRTUAL_ENV=/data/cache/venvs/ml"
  "PYTHONUSERBASE=/data/cache/pyuser"
  "TORCHINDUCTOR_CACHE_DIR=/data/cache/torchinductor"
  "TRITON_CACHE_DIR=/data/cache/triton"
  "TORCH_HOME=/data/cache/torch"
  "HF_HOME=/data/cache/huggingface"
  "PIP_CACHE_DIR=/data/cache/pip"
  "PIPX_HOME=/data/cache/pipx"
  "PIPX_BIN_DIR=/data/cache/bin"
  "DISABLE_AUTOUPDATER=1"
  "PLAYWRITER_WEBGPU=1"
  "VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/radeon_icd.json"
  "LIBVA_DRIVER_NAME=radeonsi"
  "PLAYWRITER_BROWSER_PATH=/usr/local/bin/chrome"
  "PLAYWRITER_CHROMIUM_ARGS=--enable-unsafe-webgpu --enable-features=Vulkan"
)
