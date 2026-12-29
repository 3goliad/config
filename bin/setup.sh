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
#   CONFIG_DIR    where to clone/update it (default: $HOME/config)
#   HM_CONFIG     home-manager configuration name (default: auto from OS)

set -eu

CONFIG_REPO="${CONFIG_REPO:-https://github.com/3goliad/config.git}"
CONFIG_DIR="${CONFIG_DIR:-$HOME/config}"

log() { printf '\033[1;34m[setup]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[setup error]\033[0m %s\n' "$*" >&2; }

# ---------------------------------------------------------------------------
# 1. Detect the platform and pick a home-manager configuration name.
# ---------------------------------------------------------------------------
case "$(uname -s)" in
  Linux*)  OS=linux;  DEFAULT_HM_CONFIG="jam@fedora" ;;
  Darwin*) OS=darwin; DEFAULT_HM_CONFIG="jmaldona@L2JNR761CM" ;;
  *) err "unsupported OS: $(uname -s)"; exit 1 ;;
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
  log "Nix not found; installing via the Determinate Systems installer"
  # The Determinate installer is idempotent and works on both Linux and macOS.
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

# Enable flakes + nix-command in the user config if not already set.
mkdir -p "$HOME/.config/nix"
NIX_CONF="$HOME/.config/nix/nix.conf"
touch "$NIX_CONF"
if ! grep -q '^experimental-features' "$NIX_CONF" 2>/dev/null \
   || ! grep -q 'flakes' "$NIX_CONF" 2>/dev/null; then
  log "enabling nix-command + flakes in $NIX_CONF"
  # Remove any existing experimental-features line, then append.
  grep -v '^experimental-features' "$NIX_CONF" > "$NIX_CONF.tmp" || true
  printf 'experimental-features = nix-command flakes\n' >> "$NIX_CONF.tmp"
  mv "$NIX_CONF.tmp" "$NIX_CONF"
fi

# ---------------------------------------------------------------------------
# 3. Clone or update the config repo.
# ---------------------------------------------------------------------------
if [ -d "$CONFIG_DIR/.git" ]; then
  log "updating $CONFIG_DIR"
  git -C "$CONFIG_DIR" pull --ff-only || \
    err "pull failed (local changes?) — resolve and re-run"
else
  log "cloning $CONFIG_REPO -> $CONFIG_DIR"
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
# `--backup` renames any pre-existing conflicting file/dir to <name>.backup
# instead of failing. This makes the first run safe on a machine that still
# has chezmoi (or hand-written) files in place; subsequent runs are no-ops
# for files already managed by home-manager.
log "running: home-manager switch --flake $CONFIG_DIR#$HM_CONFIG --backup"
home-manager switch --flake "$CONFIG_DIR#$HM_CONFIG" --backup

# ---------------------------------------------------------------------------
# 6. Done.
# ---------------------------------------------------------------------------
log "done. Restart your shell (or log out/in) so the new PATH and profile take effect."
log "Existing files that were in the way are now alongside as *.backup; review and remove them."
log "Next time: 'home-manager switch --flake ~/config#$HM_CONFIG'"
