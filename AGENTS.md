# AGENTS.md

Nix flake + home-manager configuration for two hosts (`jam@fedora`, `jmaldona@L2JNR761CM`), replacing chezmoi/mise for the user-level parts. No build/test/lint suite; validate with Nix itself.

## Commands

- `nix build '.#homeConfigurations."jam@fedora".activationPackage' --dry-run` — type-check the Linux config without installing
- `nix build '.#homeConfigurations."jmaldona@L2JNR761CM".activationPackage' --dry-run` — same for macOS
- `home-manager switch --flake .#jam@fedora --backup` — apply to this host (use `jmaldona@L2JNR761CM` on macOS). `--backup` renames pre-existing conflicting files to `*.backup` instead of failing.
- `sh bin/setup.sh` — idempotent bootstrap (installs Nix + home-manager if missing, clones/updates this repo, applies). Also usable as `curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh`.

## Layout

- `flake.nix` — inputs (nixpkgs + home-manager; check this file for the release branches and `flake.lock` for exact pinned revisions) and the two `homeConfigurations`.
- `home/common.nix` — shared: packages, fonts, `programs.git`, and every static dotfile. The bulk of the config; edit here by default.
- `home/jam-linux.nix` / `home/jam-mac.nix` — per-host: username/home directory, git identity, mise work profile (Mac), uv indexes (Mac), and host imports (common + platform scripts).
- `files/` — verbatim files sourced by `xdg.configFile` / `home.file` (nvim, emacs, sway, waybar, dunst, fuzzel, ghostty, containers, yamllint, editorconfig, `environment.d`, `~/.local/bin` scripts, colima, mise, uv, shell rc files, and the Iosevka build plan).
- `home/fonts.nix` — builds the custom Iosevka families from `files/iosevka/private-build-plans.toml`; Linux uses fontconfig, macOS links the TTFs into `~/Library/Fonts`.

## Conventions

- **Static dotfiles are verbatim symlinks into the Nix store** (immutable, rollback-able) via `xdg.configFile` / `home.file`. Add a program's config here unless home-manager has a module for it — in which case prefer `programs.<x>` / `services.<x>`.
- **The Nix store is read-only.** Apps that write to their config dir need special handling:
  - Emacs: `~/.config/emacs` is a mutable out-of-store symlink to `~/config/files/config/emacs` so edits (including `custom.el`) are written directly into the repo. Disposable state (`package-user-dir`, `recentf`, `savehist`, autosaves) is redirected to `~/.local/state/emacs` by `early-init.el`/`lisp/settings.el`.
  - pi agent reads *and writes* `~/.pi/agent/{models,settings}.json`: seeded by an activation script (not managed as symlinks) so pi can update them freely.
  - nvim `vim.pack` lock file is intentionally not shipped; `init.lua` pins plugin versions inline.
- **Two `home.file` / `xdg.configFile` blocks can't target the same path.** Common defaults use `lib.mkDefault` so a per-host override wins without a conflict (see `uv/uv.toml`).
- **Language runtimes still come from mise** (shipped config files), not Nix. GUI apps stay on `brew cask`/`mas`. The desktop environment (sway/waybar/dunst/fuzzel) stays system-level via dnf on non-NixOS.
- **`home.stateVersion` is a one-way door** — current value is in `home/common.nix`; set on first switch, never change.
- No secrets in this repo yet (the two hosts use different credentials). When needed, add `sops-nix` or `agenix`.
