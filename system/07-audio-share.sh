#!/usr/bin/env bash
# 07-audio-share.sh — Build audio-share (as-cmd) from source with protobuf/asio patches,
# install runtime nftables helper, narrow NOPASSWD sudoers rule, and audio-share-{up,down,restart}.
# Ported from pkgs/audio-share.nix + nixos/audio-share.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

log "Installing audio-share build & runtime dependencies"
pacman_install \
  cmake gcc pkgconf git \
  asio cxxopts fmt pipewire protobuf spdlog zlib \
  iproute2 gawk wofi libnotify procps-ng nftables

if [ ! -x /usr/local/bin/as-cmd ]; then
  log "Building audio-share v${AUDIO_SHARE_VERSION} (as-cmd) from source"
  tmpdir="$(mktemp -d)"
  trap 'rm -rf "$tmpdir"' EXIT

  git clone --depth 1 --branch "v${AUDIO_SHARE_VERSION}" \
    https://github.com/mkckr0/audio-share.git "$tmpdir/audio-share"

  (
    cd "$tmpdir/audio-share/server-core"

    # Apply the 3 modern protobuf/asio compatibility patches from pkgs/audio-share.nix
    python3 - <<'PY'
from pathlib import Path

cm = Path("CMakeLists.txt")
text = cm.read_text()
text = text.replace(
    "protobuf_generate_cpp(PROTO_SRCS PROTO_HDRS ../protos/client.proto)",
    'protobuf_generate(LANGUAGE cpp OUT_VAR PROTO_SRCS PROTOS "${CMAKE_CURRENT_SOURCE_DIR}/../protos/client.proto" IMPORT_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/../protos" PROTOC_OUT_DIR "${CMAKE_CURRENT_BINARY_DIR}")',
)
text = text.replace(
    "find_package(asio CONFIG REQUIRED)",
    "add_library(asio::asio INTERFACE IMPORTED)",
)
cm.write_text(text)

nm = Path("src/network_manager.cpp")
nm.write_text(nm.read_text().replace("_ioc->post(", "asio::post(*_ioc, "))
PY

    cmake -B build -DCMAKE_BUILD_TYPE=Release -DAUDIO_SHARE_STATIC_LIBCPP=OFF -DCMAKE_INSTALL_PREFIX=/usr/local
    cmake --build build -j"$(nproc)"
    install -m 0755 build/bin/as-cmd /usr/local/bin/as-cmd 2>/dev/null \
      || install -m 0755 build/as-cmd /usr/local/bin/as-cmd
  )
  rm -rf "$tmpdir"
  trap - EXIT
else
  log "as-cmd already installed at /usr/local/bin/as-cmd — skipping build"
fi

# Install root nftables firewall helper + narrow sudoers rule
install_file 0755 "$REPO_DIR/system/bin/audio-share-firewall" /usr/local/libexec/audio-share-firewall

tmpdir_sudo="$(mktemp)"
sed "s|^valenyala |${USERNAME} |" "$REPO_DIR/system/etc/sudoers.d/audio-share" > "$tmpdir_sudo"
visudo -cf "$tmpdir_sudo"
install -m 0440 "$tmpdir_sudo" /etc/sudoers.d/audio-share
rm -f "$tmpdir_sudo"

# Install user wrappers
for bin in audio-share-up audio-share-down audio-share-restart; do
  install_file 0755 "$REPO_DIR/system/bin/$bin" "/usr/local/bin/$bin"
done

ok "audio-share (as-cmd + wrappers + nftables helper) configured."
