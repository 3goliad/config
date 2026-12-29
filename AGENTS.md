# AGENTS.md

Nix flake and home-manager configuration for two machines (`jam@fedora`,
`jmaldona@L2JNR761CM`), replacing chezmoi and mise for user-level setup.
Formatting and checks run through Nix: `nix fmt` and `nix flake check`.

## Commands

- `nix fmt` — format Nix and shell files with treefmt (nixfmt and shfmt, configured in `treefmt.nix`)
- `nix flake check` — verify formatting and build the current host's activation package (run on each host; it checks only the current system)
- `nix build '.#homeConfigurations."jam@fedora".activationPackage' --dry-run` — evaluate the Linux config without installing it
- `nix build '.#homeConfigurations."jmaldona@L2JNR761CM".activationPackage' --dry-run` — same for macOS
- `home-manager switch` — apply the config from any directory. Home-manager uses the flake at `~/.config/home-manager` and picks the configuration whose name is `$USER@hostname`. If the repo is elsewhere or the hostname does not match, pass `--flake .#<name>` explicitly. Activation stops on conflicting pre-existing files instead of moving them aside.
- `sh bin/setup.sh` — bootstrap: installs Nix and home-manager if missing, clones or updates the repo, then applies it. Also works as `curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh`.
- New files must be visible to Git before Nix can read them: run `git add -N <path>` after creating them, or `nix build` and `home-manager switch` fail with "not tracked by Git".

## Layout

- Repo root is `~/.config/home-manager` on both machines. `bin/setup.sh` clones there via `CONFIG_DIR`, and `home/common.nix` builds the Emacs out-of-store symlink target from `${config.xdg.configHome}/home-manager/files/config/emacs`. If the checkout moves, both must change.
- `flake.nix` — inputs (nixpkgs, home-manager, treefmt-nix; see this file for release branches and `flake.lock` for pinned revisions), both `homeConfigurations`, `formatter`, and `checks`.
- `treefmt.nix` — formatter configuration used by `nix fmt` and `nix flake check`.
- `home/common.nix` — shared packages, `programs.git`, shell configs, static dotfiles, Emacs, Ghostty and pi modules. Most changes go here.
- `home/jam-linux.nix` / `home/jam-mac.nix` — per-machine settings: username and home directory, git identity, Linux desktop configs, systemd session environment and fontconfig (Linux), work CLI tools and uv index (Mac). Both import common, fonts, and their platform scripts module.
- `files/` — files linked by `xdg.configFile` / `home.file`: nvim, emacs, sway, waybar, dunst, fuzzel, containers, yamllint, `~/.local/bin` scripts, colima, shell rc files, and the Iosevka build plan.
- `home/hm-profile-add.nix` — temporary fix for Nix 2.35 renaming `nix profile install` to `nix profile add`. It rewrites home-manager's `installPackages` activation step to use `add` when available and `install` otherwise. Evaluation warns once home-manager uses `add` upstream; delete the file then.
- `pkgs/emacs/` — pinned Emacs package definitions (currently `vertico-posframe` at a specific git revision), built by `pkgs/emacs/default.nix` with `epkgs.trivialBuild`.
- `pkgs/pi-coding-agent.nix` — vendored pi package. nixos-26.11 ships a pi whose model catalog is older than the current OpenRouter model ids, so this newer definition (copied from nixos-unstable) is used through `programs.pi-coding-agent.package`. Update `version` and its three hashes there; do not add nixpkgs-unstable as an input.
- `home/fonts.nix` — builds the custom Iosevka fonts from `files/iosevka/private-build-plans.toml`. Linux loads them through fontconfig; macOS links the TTFs into `~/Library/Fonts`.

## Conventions

- Static dotfiles are symlinks into the Nix store, so they are read-only and roll back with the generation. Prefer `programs.<x>` / `services.<x>` when home-manager has a module; otherwise link the file with `xdg.configFile` / `home.file`.
- Apps that write to their config directory need special handling because the Nix store is read-only:
  - Emacs: `programs.emacs` installs Nix Emacs 31.1 with `extraPackages` from Nixpkgs plus pinned definitions from `pkgs/emacs/`. `~/.config/emacs` is a mutable out-of-store symlink to `<repo>/files/config/emacs`, so edits (including `custom.el`) are written into the repo. `files/config/emacs/custom.el` stores per-machine absolute paths in `safe-local-variable-directories`; update them if the checkout moves. Disposable state (`eln-cache`, `recentf`, `savehist`, autosaves, `projects.eld`, `forge-database.sqlite`, `org-clock-save.el`, `tramp`, `transient/history.el`, `transient/values.el`) goes to `~/.local/state/emacs`, set by `early-init.el` and `lisp/settings.el`. Local Elisp under `files/config/emacs/user-lisp/` is byte-compiled and autoloaded in place by Emacs 31; its `.elc` files and `.user-lisp-autoloads.el` are gitignored. `package-archives` is nil and there are no `:ensure` forms, so packages only load from Nix or the local load-path. On macOS, `targets.darwin.copyApps` puts the Nix `Emacs.app` in `~/Applications/Home Manager Apps`.
  - pi agent uses `programs.pi-coding-agent` with `mutableSettings = true`: declared settings are merged into the writable `settings.json` on activation; auth, sessions, and caches are unmanaged. Keep pi installed through Nix: a self-install under `~/.pi/agent/bin` and `~/.pi/agent/install` (created by `pi update` or the curl installer, and linked from `~/bin/pi`) comes before `~/.nix-profile/bin` in `$PATH` and shadows the packaged version.
  - nvim's `vim.pack` lock file is not shipped; `init.lua` pins plugin versions inline.
- Two `home.file` or `xdg.configFile` entries cannot target the same path. Use per-machine modules for overrides.
- Dev tools (node, python, ruff, uv, ty, formatters) are global `home.packages`; per-project versions use a flake/shell.nix devShell with nix-direnv (`.envrc` with `use flake` or `use nix`). Other macOS GUI apps stay on `brew cask` / `mas` (Emacs.app and Ghostty.app are the exceptions, copied by home-manager). The desktop environment (sway/waybar/dunst/fuzzel) stays on system `dnf`.
- `home.stateVersion` is set once on first switch and must not change.
- No secrets are stored in this repo; the two machines use different credentials. When needed, add `sops-nix` or `agenix`.
