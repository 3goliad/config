#!/bin/sh
# Bootstrap and apply the home-manager configuration from
# github.com/3goliad/config.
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
#   CONFIG_DIR    where to clone/update it (default:
#                 $XDG_CONFIG_HOME/home-manager, i.e. ~/.config/home-manager)
#   HM_CONFIG     home-manager configuration name (default: auto from OS)

set -eu

CONFIG_REPO="${CONFIG_REPO:-https://github.com/3goliad/config.git}"
# Under ~/.config so a bare `home-manager switch` finds the flake, matching
# the Emacs symlink target in home/common.nix.
CONFIG_DIR="${CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/home-manager}"

log() { printf '\033[1;34m[setup]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[setup error]\033[0m %s\n' "$*" >&2; }

# ---------------------------------------------------------------------------
# 1. Detect the platform and pick a home-manager configuration name.
# ---------------------------------------------------------------------------
case "$(uname -s)" in
    Linux*)
        OS=linux
        DEFAULT_HM_CONFIG="jam@fedora"
        ;;
    Darwin*)
        OS=darwin
        DEFAULT_HM_CONFIG="jmaldona@L2JNR761CM"
        ;;
    *)
        err "unsupported OS: $(uname -s)"
        exit 1
        ;;
esac
HM_CONFIG="${HM_CONFIG:-$DEFAULT_HM_CONFIG}"
log "platform=$OS  configuration=$HM_CONFIG"

# ---------------------------------------------------------------------------
# 2. Ensure Nix is installed (with flakes enabled).
# ---------------------------------------------------------------------------
# Make the Nix profile available even in a bare curl|sh shell.
for d in "$HOME/.nix-profile/bin" "/nix/var/nix/profiles/default/bin"; do
    [ -d "$d" ] && PATH="$d:$PATH"
done
export PATH

if ! command -v nix >/dev/null 2>&1; then
    if [ "$OS" = darwin ]; then
        # Upstream Nix does not support single-user mode on macOS, and the
        # Determinate package installer is the supported way to get the
        # multi-user daemon. Do not try to install Nix behind the user's back.
        err "Nix not found on macOS. Install Determinate Nix from the package installer first:"
        err "  https://install.determinate.systems/determinate-pkg/stable/Universal"
        err "Then re-run this script."
        exit 1
    fi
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
# 3. Clone or update the config repo.
# ---------------------------------------------------------------------------
if [ -d "$CONFIG_DIR/.git" ]; then
    log "updating $CONFIG_DIR"
    git -C "$CONFIG_DIR" pull --ff-only \
        || err "pull failed (local changes?) — resolve and re-run"
else
    log "cloning $CONFIG_REPO -> $CONFIG_DIR"
    mkdir -p "$(dirname "$CONFIG_DIR")"
    git clone "$CONFIG_REPO" "$CONFIG_DIR"
fi

# ---------------------------------------------------------------------------
# 4. Install the home-manager command into the Nix profile (once).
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
# 5. Apply the configuration.
# ---------------------------------------------------------------------------
# Fail on pre-existing conflicting files/directories instead of moving them
# aside automatically, so each collision can be resolved deliberately.
log "running: home-manager switch --flake $CONFIG_DIR#$HM_CONFIG"
home-manager switch --flake "$CONFIG_DIR#$HM_CONFIG"

# ---------------------------------------------------------------------------
# 6. Done.
# ---------------------------------------------------------------------------
log "done. Restart your shell (or log out/in) so the new PATH and profile take effect."
log "Next time: cd $CONFIG_DIR && home-manager switch --flake .#$HM_CONFIG"
