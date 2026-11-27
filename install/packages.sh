#!/usr/bin/env bash
# shellcheck source=install/sources.conf
source "$ROOT/install/sources.conf"

install_packages() {
  local -a packages hardware
  local package
  mapfile -t packages < <(read_manifest "$ROOT/install/packages")
  mapfile -t hardware < <(hardware_packages | sort -u)
  sudo apt-get update
  for package in "${hardware[@]}"; do
    if apt-cache show "$package" >/dev/null 2>&1; then
      packages+=("$package")
    else
      printf 'Optional hardware package unavailable: %s; check Debian non-free-firmware sources.\n' "$package" >&2
    fi
  done
  sudo apt-get install --no-install-recommends -- "${packages[@]}"
}
download_checked() {
  local url=$1 destination=$2 checksum=$3
  curl --fail --location --retry 3 --proto '=https' --output "$destination" "$url"
  printf '%s  %s\n' "$checksum" "$destination" | sha256sum --check -
}
checkout_source() {
  local url=$1 revision=$2 destination=$3
  git init -q "$destination"
  git -C "$destination" fetch --quiet --depth 1 "$url" "$revision"
  git -C "$destination" checkout --quiet --detach FETCH_HEAD
}
# Build as normal user, stage native package, install using APT.
install_local_packages() (
  set -euo pipefail
  local work stage identity stamp package current patch_file zig
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  stamp="$STATE/builds/debmin-local"
  mkdir -p "$(dirname "$stamp")"
  identity=$(sha256sum "$ROOT/install/packages.sh" "$ROOT/install/sources.conf" "$ROOT"/config/oxwm-patches/*.patch "$ROOT"/config/st/* "$ROOT/tests/oxwm-config.zig" | sha256sum | cut -d ' ' -f1)
  current=$(dpkg-query -W -f='${db:Status-Status} ${Version}' debmin-local 2>/dev/null || true)
  if [[ $current == "installed 1.0+${identity:0:16}" && -f $stamp && $(cat "$stamp") == "$identity" ]] &&
     [[ -x /usr/bin/oxwm && -x /usr/bin/st && -x /usr/bin/clipmenud && -x /usr/bin/codex && -r /usr/share/blesh/ble.sh ]] &&
     [[ -z $(dpkg -V debmin-local 2>/dev/null) ]]; then
    printf 'Unchanged local package build.\n'
    return
  fi
  stage="$work/stage"
  mkdir -p "$stage"/{DEBIAN,usr/bin,usr/share/minarch,usr/share/fonts/truetype/debmin,usr/share/doc/debmin-local}
  log 'Build pinned OXWM and apply all four patches'
  download_checked "https://ziglang.org/download/$ZIG_VERSION/zig-x86_64-linux-$ZIG_VERSION.tar.xz" "$work/zig.tar.xz" "$ZIG_SHA"
  tar -xJf "$work/zig.tar.xz" -C "$work"
  zig="$work/zig-x86_64-linux-$ZIG_VERSION/zig"
  [[ $("$zig" version) == "$ZIG_VERSION" ]]
  checkout_source https://github.com/tonybanters/oxwm.git "$OXWM_REV" "$work/oxwm"
  for patch_file in "$ROOT"/config/oxwm-patches/*.patch; do
    patch -d "$work/oxwm" -p1 < "$patch_file"
  done
  cp -a "$ROOT/config/oxwm" "$work/oxwm/minarch-config"
  cat "$ROOT/tests/oxwm-config.zig" >> "$work/oxwm/tests/lua_config_tests.zig"
  (cd "$work/oxwm"; "$zig" build -Doptimize=ReleaseSmall; "$zig" build test -Doptimize=ReleaseSmall)
  install -m755 "$work/oxwm/zig-out/bin/oxwm" "$stage/usr/bin/oxwm"
  "$stage/usr/bin/oxwm" --validate "$ROOT/config/oxwm/config.lua"
  log 'Build pinned ble.sh'
  checkout_source https://github.com/akinomyoga/ble.sh.git "$BLE_REV" "$work/ble"
  checkout_source https://github.com/akinomyoga/blesh-contrib.git "$BLE_CONTRIB_REV" "$work/ble/contrib"
  make -C "$work/ble" -j2
  make -C "$work/ble" install PREFIX=/usr DESTDIR="$stage"
  test -r "$stage/usr/share/blesh/ble.sh"
  log 'Build patched st'
  download_checked "https://dl.suckless.org/st/st-$ST_VERSION.tar.gz" "$work/st.tar.gz" "$ST_SHA"
  tar -xzf "$work/st.tar.gz" -C "$work"
  patch -d "$work/st-$ST_VERSION" -p1 < "$ROOT/config/st/0001-scrollback-and-urls.patch"
  cp "$ROOT/config/st/config.h" "$work/st-$ST_VERSION/config.h"
  make -C "$work/st-$ST_VERSION" X11INC=/usr/include X11LIB="/usr/lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
  install -m755 "$work/st-$ST_VERSION/st" "$stage/usr/bin/st"
  install -m755 "$ROOT/config/st/minarch-shell" "$stage/usr/bin/minarch-shell"
  install -m644 "$ROOT/config/st/bashrc" "$stage/usr/share/minarch/bashrc"
  install -Dm644 "$work/st-$ST_VERSION/st.1" "$stage/usr/share/man/man1/st.1"
  install -m644 "$work/st-$ST_VERSION/LICENSE" "$stage/usr/share/doc/debmin-local/st-LICENSE"
  log 'Build clipboard tools'
  checkout_source https://github.com/cdown/clipnotify.git "$CLIPNOTIFY_TAG" "$work/clipnotify"
  make -C "$work/clipnotify"
  install -m755 "$work/clipnotify/clipnotify" "$stage/usr/bin/clipnotify"
  checkout_source https://github.com/cdown/clipmenu.git "$CLIPMENU_TAG" "$work/clipmenu"
  for package in clipmenu clipmenud clipdel clipctl; do
    install -m755 "$work/clipmenu/$package" "$stage/usr/bin/$package"
  done
  log 'Install fonts and official Codex binary'
  download_checked "https://github.com/ryanoasis/nerd-fonts/releases/download/$FONT_VERSION/JetBrainsMono.tar.xz" "$work/font.tar.xz" "$FONT_SHA"
  mkdir "$work/fonts"
  tar -xJf "$work/font.tar.xz" -C "$work/fonts"
  find "$work/fonts" -type f -name '*.ttf' -exec install -m644 -t "$stage/usr/share/fonts/truetype/debmin" {} +
  compgen -G "$stage/usr/share/fonts/truetype/debmin/*.ttf" >/dev/null
  download_checked "https://github.com/openai/codex/releases/download/$CODEX_VERSION/codex-x86_64-unknown-linux-musl.tar.gz" "$work/codex.tar.gz" "$CODEX_SHA"
  tar -xzf "$work/codex.tar.gz" -C "$work"
  install -m755 "$work/codex-x86_64-unknown-linux-musl" "$stage/usr/bin/codex"
  "$stage/usr/bin/codex" --version
  ln -s fdfind "$stage/usr/bin/fd"
  ln -s batcat "$stage/usr/bin/bat"
  cat > "$stage/DEBIAN/control" <<CONTROL
Package: debmin-local
Version: 1.0+${identity:0:16}
Architecture: amd64
Maintainer: Debmin maintainers <maintainers@localhost>
Depends: bash, libx11-6, libxft2, libxinerama1, libfontconfig1, libxext6, libxfixes3, libncurses6, ncurses-term, fd-find, bat, xsel, xclip, suckless-tools
Description: Pinned locally built Debmin workstation components
CONTROL
  dpkg-deb --root-owner-group --build "$stage" "$work/debmin-local.deb"
  chmod 755 "$work"
  sudo apt-get install --reinstall "$work/debmin-local.deb"
  sudo fc-cache -f
  printf '%s\n' "$identity" > "$stamp"
)
