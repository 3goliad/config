# AGENTS.md

Nix flake + home-manager configuration for two hosts (`jam@fedora`, `jmaldona@L2JNR761CM`), replacing chezmoi/mise for the user-level parts. No build/test/lint suite; validate with Nix itself.

## Commands

- `nix build '.#homeConfigurations."jam@fedora".activationPackage' --dry-run` — type-check the Linux config without installing
- `nix build '.#homeConfigurations."jmaldona@L2JNR761CM".activationPackage' --dry-run` — same for macOS
- `home-manager switch --flake .#jam@fedora` — apply from the repo root, which is `~/.config/home-manager` (use `jmaldona@L2JNR761CM` on macOS). Conflicting pre-existing files cause the switch to fail instead of being moved aside.
- `sh bin/setup.sh` — idempotent bootstrap (installs Nix + home-manager if missing, clones/updates this repo, applies). Also usable as `curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh`.
- New files must be visible to Git before Nix can read them: `git add -N <path>` (intent-to-add) right after creating them, otherwise `nix build`/`home-manager switch` fail with "not tracked by Git".

## Layout

- Repo root is `~/.config/home-manager` on both hosts — `bin/setup.sh` clones there via `CONFIG_DIR`, and `home/common.nix` derives the Emacs out-of-store symlink target from `repoRoot = "${config.xdg.configHome}/home-manager"`. Move the checkout and both must change together.
- `flake.nix` — inputs (nixpkgs + home-manager; check this file for the release branches and `flake.lock` for exact pinned revisions) and the two `homeConfigurations`.
- `home/common.nix` — shared: packages, fonts, `programs.git`, and every static dotfile. The bulk of the config; edit here by default.
- `home/jam-linux.nix` / `home/jam-mac.nix` — per-host: username/home directory, git identity, mise work profile (Mac), uv indexes (Mac), and host imports (common + platform scripts).
- `files/` — verbatim files sourced by `xdg.configFile` / `home.file` (nvim, emacs, sway, waybar, dunst, fuzzel, containers, yamllint, `environment.d`, `~/.local/bin` scripts, colima, mise, shell rc files, and the Iosevka build plan).
- `home/hm-profile-add.nix` — temporary workaround for Nix 2.35 deprecating `nix profile install` (rewrites Home Manager's `installPackages` activation to `nix profile add`, falling back to `install`). Evaluation warns once upstream uses `add`; delete it then.
- `pkgs/pi-coding-agent.nix` — the only vendored package. nixos-26.11 ships a pi whose bundled model catalog predates current OpenRouter model ids, so this newer definition (copied from nixos-unstable) is used via `programs.pi-coding-agent.package`. Bump `version` + its three hashes there; do not add nixpkgs-unstable.
- `home/fonts.nix` — builds the custom Iosevka families from `files/iosevka/private-build-plans.toml`; Linux uses fontconfig, macOS links the TTFs into `~/Library/Fonts`.

## Conventions

- **Static dotfiles are verbatim symlinks into the Nix store** (immutable, rollback-able) via `xdg.configFile` / `home.file`. Add a program's config here unless home-manager has a module for it — in which case prefer `programs.<x>` / `services.<x>`.
- **The Nix store is read-only.** Apps that write to their config dir need special handling:
  - Emacs: `~/.config/emacs` is a mutable out-of-store symlink to `<repo>/files/config/emacs` so edits (including `custom.el`) are written directly into the repo. `files/config/emacs/custom.el` also holds per-host absolute paths in `safe-local-variable-directories`; update them if the checkout moves. Disposable state (`package-user-dir`, `recentf`, `savehist`, autosaves) is redirected to `~/.local/state/emacs` by `early-init.el`/`lisp/settings.el`.
  - pi agent uses `programs.pi-coding-agent` with `mutableSettings = true`: declared settings are merged into the writable `settings.json` on activation, while runtime files (auth, sessions, caches) remain unmanaged. Keep pi Nix-managed: a self-install under `~/.pi/agent/bin` + `~/.pi/agent/install` (created by `pi update` or the curl installer, and linked from `~/bin/pi`) precedes `~/.nix-profile/bin` in `$PATH` and silently shadows the packaged version.
  - nvim `vim.pack` lock file is intentionally not shipped; `init.lua` pins plugin versions inline.
- **Two `home.file` / `xdg.configFile` blocks can't target the same path.** Prefer per-host modules when overrides are needed.
- **Language runtimes still come from mise** (shipped config files), not Nix. GUI apps stay on `brew cask`/`mas`. The desktop environment (sway/waybar/dunst/fuzzel) stays system-level via dnf on non-NixOS.
- **`home.stateVersion` is a one-way door** — current value is in `home/common.nix`; set on first switch, never change.
- No secrets in this repo yet (the two hosts use different credentials). When needed, add `sops-nix` or `agenix`.
