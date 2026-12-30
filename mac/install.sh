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

install_file() { # src dest [mode]
    local src="$1" dest="$2" mode="${3:-0644}"
    mkdir -p "$(dirname "$dest")"
    backup "$dest"
    install -m "$mode" "$src" "$dest"
}

install_tree() { # srcdir destdir
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")"
    backup "$dest"
    cp -R "$src" "$dest"
}

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required: https://brew.sh" >&2
    exit 1
fi

log "Installing Homebrew packages"
brew bundle --file "$BUNDLE_DIR/Brewfile"

log "Installing shell configuration"
mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.config/ghostty"
install_file files/bash_profile "$HOME/.bash_profile"
install_file files/bashrc "$HOME/.bashrc"
install_file files/zshenv "$HOME/.zshenv"
install_file files/zshrc "$HOME/.zshrc"

backup "$HOME/.profile"
cat >"$HOME/.profile" <<'PROFILE'
#!/bin/sh
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"
export EDITOR=nvim
export TERMINAL=ghostty
export SHELL=/bin/bash
export COLIMA_HOME="$HOME/.config/colima"

# Force ty to remember that I use uv
export TY_UV=1
PROFILE

log "Installing config files"
for d in files/config/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    case "$name" in
        emacs | ghostty) continue ;;
        *) install_tree "$d" "$HOME/.config/$name" ;;
    esac
done
install_tree files/config/emacs "$HOME/.config/emacs"
log "Installing Colima configuration"
install_tree files/colima "$HOME/.config/colima"
log "Installing local Emacs package archive"
install_tree local-elpa "$HOME/.config/emacs/local-elpa"
chmod -R u+w "$HOME/.config/emacs/local-elpa"
install_file ghostty-config "$HOME/.config/ghostty/config"

for f in files/local/bin/*; do
    [ -f "$f" ] || continue
    install_file "$f" "$HOME/.local/bin/$(basename "$f")" 0755
done

log "Installing git configuration"
install_file gitconfig "$HOME/.gitconfig"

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
