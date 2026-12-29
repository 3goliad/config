# config

Nix flake and home-manager configuration for two machines. It replaces
`chezmoi` and `mise` for user-level configuration.

Hosts:

- `jam@fedora` — personal Linux laptop (x86_64-linux)
- `jmaldona@L2JNR761CM` — work macOS machine (aarch64-darwin)

## Layout

The repo is checked out at `~/.config/home-manager` on both machines.

```
~/.config/home-manager/
├── flake.nix              inputs, both homeConfigurations, formatter, checks
├── treefmt.nix            formatting config (nixfmt, shfmt)
├── home/
│   ├── common.nix         shared packages, git, shell configs, static files, Emacs/Ghostty/pi
│   ├── jam-linux.nix      personal git identity, Linux desktop configs, fontconfig
│   ├── jam-mac.nix        work identity, Artifactory index, work CLI tools
│   ├── fonts.nix          custom Iosevka fonts
│   ├── hm-profile-add.nix temporary fix for the nix profile warning
│   └── scripts-*.nix      per-platform scripts
├── pkgs/
│   ├── emacs/             pinned Emacs packages (vertico-posframe)
│   └── pi-coding-agent.nix   vendored pi package
├── files/                 files linked in by xdg.configFile / home.file
│   ├── bash_profile, bashrc, zshenv, zshrc   → $HOME
│   ├── environment.d/      → ~/.config/environment.d
│   ├── config/
│   │   ├── nvim/, emacs/
│   │   ├── sway/, waybar/, dunst/, fuzzel/   (Linux desktop)
│   │   └── containers/, yamllint/
│   ├── colima/             → ~/.config/colima (macOS)
│   └── local/bin/          → ~/.local/bin
└── bin/setup.sh           bootstrap script
```

## Usage

Apply the configuration from any directory:

```
home-manager switch
```

With no arguments, home-manager uses the flake at `~/.config/home-manager`
and picks the configuration named `$USER@hostname`. If the repo is somewhere
else, or the machine's hostname does not match a configuration name, pass it
explicitly:

```
home-manager switch --flake .#jam@fedora          # or jmaldona@L2JNR761CM
```

If a file managed by home-manager already exists at a target path, activation
stops and lists the conflict instead of moving the file aside. Resolve it
manually and run `switch` again.

### Fresh machine

```
curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh
```

`bin/setup.sh` installs Nix (if missing), enables flakes, clones the repo to
`~/.config/home-manager` (override with `CONFIG_DIR`), installs the
`home-manager` command, and runs `home-manager switch`.

### Project environments

Shared dev tools (node, python, ruff, uv, ty, formatters) come from
`home.packages` in `home/common.nix`. For a project that needs different
versions, add a `flake.nix` with a `devShells.<system>.default` output, then
an `.envrc` containing `use flake`, and run `direnv allow` in that directory.
nix-direnv caches the shell and reloads it when the flake changes. A project
with a `shell.nix` can use `use nix` in `.envrc` instead.

mise version files (`.tool-versions`, `.python-version`, `.node-version`,
`mise.toml`) are no longer read; move any version pins you still need into the
project's Nix shell.

## How files are managed

Most config files are symlinks into the Nix store, so they are read-only.
Emacs is the exception: `~/.config/emacs` links to
`~/.config/home-manager/files/config/emacs` so edits go directly into the
repo.

Some programs write to their own config directory, so those paths are handled
separately:

- **Emacs**: `programs.emacs` installs Nix Emacs 31.1 with packages from
  Nixpkgs and pinned package definitions in `pkgs/emacs/` (currently
  `vertico-posframe`). Config itself is the mutable `~/.config/emacs` link to
  `files/config/emacs`. `early-init.el` and `lisp/settings.el` send disposable
  state (`eln-cache`, `recentf`, `savehist`, autosaves, `projects.eld`,
  `forge-database.sqlite`, `org-clock-save.el`, `tramp`, `transient/history.el`, `transient/values.el`) to `~/.local/state/emacs`.
  `custom.el` stays in the repo. Local Elisp under
  `files/config/emacs/user-lisp/` is byte-compiled and autoloaded in place by
  Emacs 31; generated `.elc` files and `.user-lisp-autoloads.el` are
  gitignored. `package-archives` is nil and `use-package` has no `:ensure`
  forms, so packages only load from Nix or the local load-path.
- **pi agent**: `programs.pi-coding-agent` runs with `mutableSettings = true`
  and merges the declared settings into `settings.json` on activation. Auth,
  sessions, and caches are not managed. Keep pi installed through Nix: a
  self-install under `~/.pi/agent/bin` (created by `pi update` or the curl
  installer, and linked from `~/bin/pi`) comes before `~/.nix-profile/bin` in
  `$PATH` and shadows the Nix package.
- **Colima**: config is linked read-only under `~/.config/colima`, with
  `COLIMA_HOME` set to match. Colima only reads it; if it starts needing to
  write there, stop managing it in Nix.
- **nvim `vim.pack`**: the lock file is not shipped. `init.lua` pins plugin
  versions, and nvim writes the lock file itself.

## Not on Nix yet

- Other macOS GUI apps come from `brew cask` and `mas`; Emacs.app and
  Ghostty.app are copied into `~/Applications/Home Manager Apps` by
  home-manager.
- The Linux desktop (sway, waybar, dunst, fuzzel) comes from `dnf`.
- Secrets are not managed. Add `sops-nix` or `agenix` as a flake input and a
  module in `common.nix` when needed.

## Formatting and checks

Run these before committing:

```
nix fmt
nix flake check
```

`nix fmt` formats Nix and shell files with treefmt (nixfmt and shfmt). `nix flake check` verifies formatting and builds the current host's activation package. Run it on each host; by default it checks only the local system.

## Editing

- User package: add to `home.packages` in `common.nix`, or to the host file if
  only that machine needs it.
- Program with a home-manager module: use `programs.<x>` or `services.<x>`
  rather than linking a file.
- Static file: put it under `files/` and reference it from `xdg.configFile`
  (for `~/.config`) or `home.file` (for `$HOME`).
- Third machine: add `home/jam-<name>.nix` that imports `common.nix`, the
  fonts and scripts modules it needs, plus entries in `hosts` and
  `homeConfigurations` in `flake.nix`.
- Update pi: change `version` and the `src.hash` / `modelData.hash` /
  `npmDepsHash` fields in `pkgs/pi-coding-agent.nix` (steps are in the file
  header). Ready-made hashes can be copied from nixos-unstable's copy.
- Add an Emacs package: add it to `programs.emacs.extraPackages` in
  `home/common.nix`; to pin one to a specific revision, define it in
  `pkgs/emacs/default.nix` and include it there.
