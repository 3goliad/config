#!/usr/bin/env bash
# Apply the macOS bundle produced by `nix build .#packages.x86_64-linux.mac-bundle`.
# Runs on macOS without Nix; unpack the tarball and execute ./install.sh.
set -euo pipefail

BUNDLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$BUNDLE_DIR"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
REPO_DIR="$CONFIG_HOME/home-manager"
REPO_EMACS_CONFIG="$REPO_DIR/files/config/emacs"
EMACS_CONFIG="$CONFIG_HOME/emacs"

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

install_tree() { # srcdir destdir
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")"
    backup "$dest"
    cp -Rp "$src" "$dest"
}

if [ -e "$EMACS_CONFIG" ] && [ ! -L "$EMACS_CONFIG" ]; then
    echo "Error: $EMACS_CONFIG exists and is not a symlink; move it aside and re-run." >&2
    exit 1
fi
if [ ! -d "$REPO_EMACS_CONFIG" ]; then
    echo "Error: $REPO_EMACS_CONFIG not found; run bin/setup.sh first." >&2
    exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required: https://brew.sh" >&2
    exit 1
fi

log "Installing Homebrew packages"
brew bundle --file "$BUNDLE_DIR/Brewfile"

log "Installing dotfiles"
install_entries dotfiles "$HOME"

log "Installing config files"
install_entries config "$CONFIG_HOME"

log "Installing local Emacs package archive"
install_tree local-elpa "$DATA_HOME/local-elpa"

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

log "Linking Emacs configuration to $REPO_EMACS_CONFIG"
mkdir -p "$CONFIG_HOME"
rm -f "$EMACS_CONFIG"
ln -s "$REPO_EMACS_CONFIG" "$EMACS_CONFIG"

log "Done. Open a new shell (or source ~/.profile) to pick up PATH changes."
log "Emacs will install packages from the local archive on first launch."
