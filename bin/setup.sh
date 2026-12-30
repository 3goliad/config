#!/bin/sh
# Bootstrap and apply the configuration from github.com/3goliad/config.
#
# Idempotent: safe to run repeatedly, on a fresh machine or an
# existing one.
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh
# or:
#   sh bin/setup.sh
#
# Environment overrides:
#   CONFIG_REPO   git URL of the config repo (default: github.com/3goliad/config)
#   HM_CONFIG     home-manager configuration name (default: jam@fedora, Linux only)
#   XDG_CONFIG_HOME  config root; repo is always $XDG_CONFIG_HOME/home-manager
#   XDG_CACHE_HOME   cache root for the downloaded macOS bundle

set -eu

CONFIG_REPO="${CONFIG_REPO:-https://github.com/3goliad/config.git}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
REPO_DIR="$CONFIG_HOME/home-manager"

log() { printf '\033[1;34m[setup]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[setup error]\033[0m %s\n' "$*" >&2; }

# ---------------------------------------------------------------------------
# 1. Detect platform.
# ---------------------------------------------------------------------------
case "$(uname -s)" in
    Linux) PLATFORM=linux ;;
    Darwin) PLATFORM=macos ;;
    *)
        err "unsupported OS: $(uname -s)"
        exit 1
        ;;
esac
log "platform=$PLATFORM"

# ---------------------------------------------------------------------------
# 2. Clone or update the config repo.
# ---------------------------------------------------------------------------
if [ -d "$REPO_DIR/.git" ]; then
    log "updating $REPO_DIR"
    if ! git -C "$REPO_DIR" pull --ff-only; then
        err "pull failed (local changes?) — resolve and re-run"
        exit 1
    fi
else
    log "cloning $CONFIG_REPO -> $REPO_DIR"
    mkdir -p "$CONFIG_HOME"
    git clone "$CONFIG_REPO" "$REPO_DIR"
fi

# ---------------------------------------------------------------------------
# 3. macOS: download and apply the latest CI-built bundle.
# ---------------------------------------------------------------------------
if [ "$PLATFORM" = macos ]; then
    CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
    BUNDLE_DIR="$CACHE_HOME/jam-mac-bundle"

    log "downloading latest mac bundle"
    rm -rf "$BUNDLE_DIR"
    mkdir -p "$BUNDLE_DIR"
    if ! (
        cd "$REPO_DIR"
        gh release download \
            --pattern 'jam-mac-bundle-*.tar.gz' \
            --pattern 'jam-mac-bundle-*.tar.gz.sha256' \
            --dir "$BUNDLE_DIR" \
            --clobber
    ); then
        err "failed to download latest release bundle"
        exit 1
    fi

    asset=""
    for f in "$BUNDLE_DIR"/jam-mac-bundle-*.tar.gz; do
        [ -f "$f" ] && asset="$f"
    done
    if [ -z "$asset" ]; then
        err "no bundle tarball found in release"
        exit 1
    fi

    log "verifying checksum"
    expected="$(awk '{print $1}' "$asset.sha256")"
    actual="$(shasum -a 256 "$asset" | awk '{print $1}')"
    if [ "$expected" != "$actual" ]; then
        err "checksum mismatch for $(basename "$asset")"
        exit 1
    fi

    log "unpacking bundle"
    tar -xzf "$asset" -C "$BUNDLE_DIR"
    log "running Mac bundle installer"
    bash "$BUNDLE_DIR/install.sh"
    log "done."
    exit 0
fi

# ---------------------------------------------------------------------------
# 4. Linux: pick the home-manager configuration name.
# ---------------------------------------------------------------------------
HM_CONFIG="${HM_CONFIG:-jam@fedora}"
log "configuration=$HM_CONFIG"

# ---------------------------------------------------------------------------
# 5. Ensure Nix is installed (with flakes enabled).
# ---------------------------------------------------------------------------
# Make the Nix profile available even in a bare curl|sh shell.
for d in "$HOME/.nix-profile/bin" "/nix/var/nix/profiles/default/bin"; do
    [ -d "$d" ] && PATH="$d:$PATH"
done
export PATH

if ! command -v nix >/dev/null 2>&1; then
    log "Nix not found; installing via the Determinate Systems installer"
    # The Determinate installer is idempotent; on Linux it sets up multi-user Nix.
    sh -c "$(curl -fsSL https://install.determinate.systems/nix)" -- install
    # The installer may require a new shell to see Nix. Source its profile hooks.
    for f in \
        "$HOME/.nix-profile/etc/profile.d/nix.sh" \
        /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh \
        /etc/profile.d/nix.sh; do
        [ -f "$f" ] && . "$f"
    done
    if ! command -v nix >/dev/null 2>&1; then
        err "Nix still not on PATH after install. Open a new shell and re-run."
        exit 1
    fi
fi

# Enable flakes + nix-command for this bootstrap process without writing
# ~/.config/nix/nix.conf. Home Manager owns that file after the switch.
export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG
}experimental-features = nix-command flakes"
log "enabling nix-command + flakes for this setup run via NIX_CONFIG"

# ---------------------------------------------------------------------------
# 6. Install the home-manager command into the Nix profile (once).
# ---------------------------------------------------------------------------
if ! command -v home-manager >/dev/null 2>&1; then
    log "installing home-manager into the Nix profile"
    nix profile install github:nix-community/home-manager/release-26.11
    for d in "$HOME/.nix-profile/bin" "/nix/var/nix/profiles/default/bin"; do
        [ -d "$d" ] && PATH="$d:$PATH"
    done
    export PATH
fi
if ! command -v home-manager >/dev/null 2>&1; then
    err "home-manager not found on PATH after install. Open a new shell and re-run."
    exit 1
fi

# ---------------------------------------------------------------------------
# 7. Apply the configuration.
# ---------------------------------------------------------------------------
# Fail on pre-existing conflicting files/directories instead of moving them
# aside automatically, so each collision can be resolved deliberately.
log "running: home-manager switch --flake $REPO_DIR#$HM_CONFIG"
home-manager switch --flake "$REPO_DIR#$HM_CONFIG"

# ---------------------------------------------------------------------------
# 8. Done.
# ---------------------------------------------------------------------------
log "done. Restart your shell (or log out/in) so the new PATH and profile take effect."
log "Next time: cd $REPO_DIR && home-manager switch --flake .#$HM_CONFIG"
