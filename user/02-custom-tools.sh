#!/usr/bin/env bash
# 02-custom-tools.sh — Build/install patched wvkbd, Atlas, Foundry (+ zksync dispatcher),
# Agave Solana CLI + Anchor, fnm, aderyn, Go recon tools, uv CLI tools, ngrok, smear, and Claude Code.
# Ported from pkgs/* and programs/{desktop/keyboard,ai,solana,security,nvim,shell/*}.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

mkdir -p "$HOME/.local/bin" "$HOME/.local/lib" "$HOME/.local/share"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:$HOME/.npm-global/bin:$PATH"

# ---------------------------------------------------------------------------
# 1. Patched wvkbd-mobintl (with Dvorak landscape layers + Super on letter panel)
# ---------------------------------------------------------------------------
if [ ! -x "$HOME/.local/bin/wvkbd-mobintl" ]; then
  log "Building patched wvkbd-mobintl from source"
  sudo pacman -S --needed --noconfirm \
    gcc make pkgconf git \
    cairo pango wayland wayland-protocols libxkbcommon scdoc

  tmpdir="$(mktemp -d)"
  git clone --depth 1 https://github.com/jjsullivan5196/wvkbd.git "$tmpdir/wvkbd"
  (
    cd "$tmpdir/wvkbd"
    patch -p1 < "$REPO_DIR/patches/wvkbd-dvorak.patch"
    make LAYOUT=mobintl
    install -m 0755 wvkbd-mobintl "$HOME/.local/bin/wvkbd-mobintl"
  )
  rm -rf "$tmpdir"
else
  log "wvkbd-mobintl already present in ~/.local/bin — skipping"
fi

# ---------------------------------------------------------------------------
# 2. Atlas file manager (v0.1.10)
# ---------------------------------------------------------------------------
if [ ! -x "$HOME/.local/bin/atlas" ]; then
  log "Installing Atlas file manager v${ATLAS_VERSION}"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/atlas.tar.gz" \
    "https://github.com/neondeex/atlas-filemanager/releases/download/v${ATLAS_VERSION}/atlas-${ATLAS_VERSION}-linux-x86_64.tar.gz"
  tar -xzf "$tmpdir/atlas.tar.gz" -C "$tmpdir"
  atlas_root="$(find "$tmpdir" -maxdepth 2 -type d -name 'bin' -printf '%h\n' | head -n 1)"
  if [ -n "$atlas_root" ]; then
    cp -a "$atlas_root/bin/." "$HOME/.local/bin/"
    [ -d "$atlas_root/share" ] && cp -a "$atlas_root/share/." "$HOME/.local/share/"
  else
    warn "Unexpected Atlas archive layout — inspect $tmpdir"
  fi
  rm -rf "$tmpdir"
else
  log "atlas already present in ~/.local/bin — skipping"
fi

# ---------------------------------------------------------------------------
# 3. Foundry (mainnet) + foundry-zksync + foundry-toolchain dispatcher
# ---------------------------------------------------------------------------
if [ ! -x "$HOME/.local/lib/foundry-mainnet/forge" ]; then
  log "Installing Foundry mainnet binaries into ~/.local/lib/foundry-mainnet"
  mkdir -p "$HOME/.local/lib/foundry-mainnet"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/foundry.tar.gz" \
    "https://github.com/foundry-rs/foundry/releases/latest/download/foundry_nightly_linux_amd64.tar.gz" \
    || warn "Could not download latest foundry nightly tarball; install via foundryup and copy into ~/.local/lib/foundry-mainnet"
  if [ -s "$tmpdir/foundry.tar.gz" ]; then
    tar -xzf "$tmpdir/foundry.tar.gz" -C "$HOME/.local/lib/foundry-mainnet"
    chmod +x "$HOME/.local/lib/foundry-mainnet"/{forge,cast,anvil,chisel} 2>/dev/null || true
  fi
  rm -rf "$tmpdir"
fi

if [ ! -x "$HOME/.local/lib/foundry-zksync/forge" ]; then
  log "Installing foundry-zksync v${FOUNDRY_ZKSYNC_VERSION} into ~/.local/lib/foundry-zksync"
  mkdir -p "$HOME/.local/lib/foundry-zksync"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/foundry-zksync.tar.gz" \
    "https://github.com/matter-labs/foundry-zksync/releases/download/foundry-zksync-v${FOUNDRY_ZKSYNC_VERSION}/foundry_zksync_v${FOUNDRY_ZKSYNC_VERSION}_linux_amd64.tar.gz"
  tar -xzf "$tmpdir/foundry-zksync.tar.gz" -C "$HOME/.local/lib/foundry-zksync"
  chmod +x "$HOME/.local/lib/foundry-zksync"/{forge,cast} 2>/dev/null || true
  rm -rf "$tmpdir"
fi

install -m 0755 "$REPO_DIR/user/bin/foundry-toolchain" "$HOME/.local/bin/foundry-toolchain"
install -m 0755 "$REPO_DIR/user/bin/forge" "$HOME/.local/bin/forge"
install -m 0755 "$REPO_DIR/user/bin/cast" "$HOME/.local/bin/cast"
[ -x "$HOME/.local/lib/foundry-mainnet/anvil" ]  && ln -sf "$HOME/.local/lib/foundry-mainnet/anvil"  "$HOME/.local/bin/anvil"
[ -x "$HOME/.local/lib/foundry-mainnet/chisel" ] && ln -sf "$HOME/.local/lib/foundry-mainnet/chisel" "$HOME/.local/bin/chisel"

# ---------------------------------------------------------------------------
# 4. Agave Solana CLI (v3.1.10) + Anchor
# ---------------------------------------------------------------------------
AGAVE_DIR="$HOME/.local/lib/agave-${AGAVE_VERSION}"
if [ ! -x "$AGAVE_DIR/bin/solana" ]; then
  log "Installing Agave Solana CLI v${AGAVE_VERSION}"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/solana.tar.bz2" \
    "https://github.com/anza-xyz/agave/releases/download/v${AGAVE_VERSION}/solana-release-x86_64-unknown-linux-gnu.tar.bz2"
  mkdir -p "$AGAVE_DIR"
  tar -xjf "$tmpdir/solana.tar.bz2" -C "$AGAVE_DIR" --strip-components=1
  rm -rf "$tmpdir"
fi
for tool in solana solana-keygen solana-test-validator spl-token cargo-build-sbf cargo-test-sbf; do
  [ -x "$AGAVE_DIR/bin/$tool" ] && ln -sf "$AGAVE_DIR/bin/$tool" "$HOME/.local/bin/$tool"
done

if command -v rustup >/dev/null 2>&1 && ! rustup show active-toolchain >/dev/null 2>&1; then
  log "Initializing rustup stable toolchain"
  rustup default stable
fi

if ! command -v anchor >/dev/null 2>&1 && command -v cargo >/dev/null 2>&1; then
  if [ "${SKIP_CARGO_TOOLS:-0}" -eq 0 ]; then
    log "Installing Anchor via avm (skip with SKIP_CARGO_TOOLS=1)"
    cargo install --git https://github.com/coral-xyz/anchor avm --force || warn "avm install failed"
    command -v avm >/dev/null 2>&1 && avm install latest && avm use latest || true
  fi
fi

# ---------------------------------------------------------------------------
# 5. fnm (Fast Node Manager)
# ---------------------------------------------------------------------------
if ! command -v fnm >/dev/null 2>&1; then
  log "Installing fnm into ~/.local/bin"
  curl -fsSL https://fnm.vercel.app/install | bash -s -- --install-dir "$HOME/.local/bin" --skip-shell
fi

# ---------------------------------------------------------------------------
# 6. Go security recon tools
# ---------------------------------------------------------------------------
if command -v go >/dev/null 2>&1; then
  go_install_if_missing() {
    local bin="$1" pkg="$2"
    if ! command -v "$bin" >/dev/null 2>&1; then
      log "go install $pkg"
      go install "$pkg" || warn "go install $pkg failed"
    fi
  }
  go_install_if_missing subfinder github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest
  go_install_if_missing httpx     github.com/projectdiscovery/httpx/cmd/httpx@latest
  go_install_if_missing amass     github.com/owasp-amass/amass/v4/...@master
  go_install_if_missing gau       github.com/lc/gau/v2/cmd/gau@latest
  go_install_if_missing dalfox    github.com/hahwul/dalfox/v2@latest
fi

# ---------------------------------------------------------------------------
# 7. Python CLI tools via uv (solc-select, slither-analyzer, neovim-remote)
# ---------------------------------------------------------------------------
if command -v uv >/dev/null 2>&1; then
  uv_tool_if_missing() {
    local bin="$1" pkg="$2"
    if ! command -v "$bin" >/dev/null 2>&1; then
      log "uv tool install $pkg"
      uv tool install "$pkg" || warn "uv tool install $pkg failed"
    fi
  }
  uv_tool_if_missing solc-select solc-select
  uv_tool_if_missing slither     slither-analyzer
  uv_tool_if_missing nvr         neovim-remote
fi

# ---------------------------------------------------------------------------
# 8. ngrok (official static binary)
# ---------------------------------------------------------------------------
if ! command -v ngrok >/dev/null 2>&1; then
  log "Installing ngrok into ~/.local/bin"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/ngrok.tgz" \
    "https://bin.equinox.io/c/bNyj1mQVY4c/ngrok-v3-stable-linux-amd64.tgz" \
    && tar -xzf "$tmpdir/ngrok.tgz" -C "$HOME/.local/bin" ngrok \
    || warn "ngrok download failed"
  rm -rf "$tmpdir"
fi

# ---------------------------------------------------------------------------
# 8b. Aderyn Solidity static analyzer (prebuilt release; not packaged in AUR)
# ---------------------------------------------------------------------------
if ! command -v aderyn >/dev/null 2>&1; then
  log "Installing aderyn v${ADERYN_VERSION} into ~/.local/bin"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/aderyn.tar.xz" \
    "https://github.com/Cyfrin/aderyn/releases/download/aderyn-v${ADERYN_VERSION}/aderyn-x86_64-unknown-linux-gnu.tar.xz" \
    && tar -xJf "$tmpdir/aderyn.tar.xz" -C "$tmpdir" \
    && install -m 0755 "$(find "$tmpdir" -type f -name aderyn | head -n 1)" "$HOME/.local/bin/aderyn" \
    || warn "aderyn download failed"
  rm -rf "$tmpdir"
fi

# ---------------------------------------------------------------------------
# 8c. smear (ffmpeg-compatible CLI; falls back to the packaged ffmpeg)
# ---------------------------------------------------------------------------
if [ ! -x "$HOME/.local/bin/smear" ]; then
  log "Installing smear v${SMEAR_VERSION} into ~/.local/bin"
  tmpdir="$(mktemp -d)"
  curl -fsSL -o "$tmpdir/smear.tar.gz" \
    "https://github.com/alecharmon/smear/releases/download/v${SMEAR_VERSION}/smear-linux-x86_64.tar.gz" \
    && echo "${SMEAR_SHA256}  $tmpdir/smear.tar.gz" | sha256sum -c --quiet - \
    && tar -xzf "$tmpdir/smear.tar.gz" -C "$tmpdir" \
    && PREFIX="$HOME/.local" "$tmpdir/smear-linux-x86_64/install.sh" \
    || warn "smear install failed"
  rm -rf "$tmpdir"
fi

# ---------------------------------------------------------------------------
# 9. AI CLIs (Claude Code native build; agy comes from antigravity-cli in 01-packages)
# ---------------------------------------------------------------------------
# Drop any old npm-installed copy so it can't shadow the native ~/.local/bin/claude.
if [ -d "$HOME/.npm-global/lib/node_modules/@anthropic-ai/claude-code" ]; then
  log "Removing npm-installed Claude Code from ~/.npm-global"
  npm_config_prefix="$HOME/.npm-global" npm uninstall --global @anthropic-ai/claude-code \
    || warn "failed to remove npm claude-code"
fi

if [ ! -x "$HOME/.local/bin/claude" ]; then
  log "Installing Claude Code (native) into ~/.local/bin"
  curl -fsSL https://claude.ai/install.sh | bash || warn "Claude Code native install failed"
fi

if ! command -v agy >/dev/null 2>&1; then
  warn "Antigravity CLI (agy) not found — install with: sudo pacman -S antigravity-cli"
fi

ok "Custom user tools installation complete."
