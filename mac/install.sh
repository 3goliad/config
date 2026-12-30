#!/usr/bin/env bash
# Apply the macOS bundle produced by `nix build .#packages.x86_64-linux.mac-bundle`.
# Runs on macOS without Nix; unpack the tarball and execute ./install.sh.
set -euo pipefail

BUNDLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$BUNDLE_DIR"

log() { printf '==> %s\n' "$*"; }

backup() {
    local p="$1"
    if [ -e "$p" ] || [ -L "$p" ]; then
        mv "$p" "$p.bak.$(date +%Y%m%d%H%M%S)"
    fi
}

install_entries() { # srcdir destdir
    local src_dir="$1" dest_dir="$2" src
    mkdir -p "$dest_dir"
    for src in "$src_dir"/* "$src_dir"/.[!.]*; do
        [ -e "$src" ] || [ -L "$src" ] || continue
        backup "$dest_dir/$(basename "$src")"
        cp -Rp "$src" "$dest_dir/"
    done
}

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required: https://brew.sh" >&2
    exit 1
fi

log "Installing Homebrew packages"
brew bundle --file "$BUNDLE_DIR/Brewfile"

log "Installing dotfiles"
install_entries dotfiles "$HOME"

log "Installing config files"
install_entries config "$HOME/.config"

log "Installing local scripts"
install_entries bin "$HOME/.local/bin"

log "Installing fonts"
mkdir -p "$HOME/Library/Fonts"
cp -f fonts/*.ttf "$HOME/Library/Fonts/"

EMACS_BIN="$(command -v emacs || true)"
if [ -z "$EMACS_BIN" ]; then
    for candidate in /Applications/Emacs.app/Contents/MacOS/Emacs \
        "$HOME/Applications/Emacs.app/Contents/MacOS/Emacs"; do
        if [ -x "$candidate" ]; then
            ln -sf "$candidate" "$HOME/.local/bin/emacs"
            break
        fi
    done
fi

log "Done. Open a new shell (or source ~/.profile) to pick up PATH changes."
log "Emacs will install packages from the local archive on first launch."
