# config

Nix flake and home-manager configuration for the Linux machine. It replaces
`chezmoi` and `mise` for user-level configuration. The work Mac (where Nix is
unavailable) is handled by the standalone bundle in `pkgs/mac-bundle.nix`
and `mac/`.

Hosts:

- `jam@fedora` — personal Linux laptop (x86_64-linux)

## Layout

The repo is checked out at `~/.config/home-manager`.

```
~/.config/home-manager/
├── flake.nix              inputs, homeConfiguration, mac bundle, formatter, checks
├── treefmt.nix            formatting config (nixfmt, shfmt)
├── home/
│   ├── common.nix         shared packages/fonts, git, shell configs, Emacs/Ghostty/pi
│   ├── jam-linux.nix      personal git identity, Linux desktop configs, scripts, session env, fontconfig
│   └── hm-profile-add.nix temporary fix for the nix profile warning
├── pkgs/
│   ├── emacs/             pinned Emacs packages (vertico-posframe)
│   ├── iosevka-custom.nix custom fonts derivation
│   ├── mac-bundle.nix     self-contained tarball for the work Mac
│   └── pi-coding-agent.nix   vendored pi package
├── mac/                   Mac bundle templates (Brewfile, configs, installer)
│   └── files/             files only used by the Mac bundle (colima, work scripts)
├── files/                 files linked in by xdg.configFile / home.file
│   ├── bash_profile, bashrc, shrc, zshenv, zshrc   → $HOME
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
home-manager switch --flake .#jam@fedora
```

If a file managed by home-manager already exists at a target path, activation
stops and lists the conflict instead of moving the file aside. Resolve it
manually and run `switch` again.

### Fresh machine

```
curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh
```

`bin/setup.sh` clones or updates the repo at
`${XDG_CONFIG_HOME:-~/.config}/home-manager`. On Linux it then installs Nix
and `home-manager` if missing and runs `home-manager switch`. On macOS it
downloads the latest CI-built bundle with `gh`, verifies its checksum, unpacks
it into `${XDG_CACHE_HOME:-~/.cache}/jam-mac-bundle`, and runs its installer.
On macOS, `git`, `gh`, `curl`, `tar`, and Homebrew must already be installed.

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
`${XDG_CONFIG_HOME:-~/.config}/home-manager/files/config/emacs` on both Linux
and macOS so edits go directly into the repo.

Some programs write to their own config directory, so those paths are handled
separately:

- **Emacs**: `programs.emacs` installs Nix Emacs 31.1 with packages from
  Nixpkgs and pinned package definitions in `pkgs/emacs/` (currently
  `vertico-posframe`). Config itself is the mutable `~/.config/emacs` link to
  `files/config/emacs`. `early-init.el` and `lisp/settings.el` send disposable
  state (`eln-cache`, `recentf`, `savehist`, autosaves, `projects.eld`,
  `forge-database.sqlite`, `org-clock-save.el`, `tramp`, `tree-sitter`, `transient/history.el`, `transient/values.el`) to `~/.local/state/emacs`.
  `custom.el` stays in the repo. Local Elisp under
  `files/config/emacs/user-lisp/` is byte-compiled and autoloaded in place by
  Emacs 31; generated `.elc` files and `.user-lisp-autoloads.el` are
  gitignored. Under Nix, `package-archives` is nil and packages come from the
  profile; the macOS bundle installs its local archive at
  `${XDG_DATA_HOME:-~/.local/share}/local-elpa`, sets `package-archives` to
  it, and enables `use-package-always-ensure` (installed packages go to
  `${XDG_DATA_HOME:-~/.local/share}/emacs/elpa`).
- **pi agent**: `programs.pi-coding-agent` runs with `mutableSettings = true`
  and merges the declared settings into `settings.json` on activation. Auth,
  sessions, and caches are not managed. Keep pi installed through Nix: a
  self-install under `~/.pi/agent/bin` (created by `pi update` or the curl
  installer, and linked from `~/bin/pi`) comes before `~/.nix-profile/bin` in
  `$PATH` and shadows the Nix package.
- **Colima**: config lives under `mac/files/colima` for the Mac bundle; the
  Linux home configuration no longer manages it.
- **nvim `vim.pack`**: the lock file is not shipped. `init.lua` pins plugin
  versions, and nvim writes the lock file itself.

## Not on Nix yet

- The work Mac uses the standalone bundle (`mac/Brewfile` + `mac/install.sh`),
  not home-manager. Pushes to `main` trigger
  `.github/workflows/mac-bundle.yml`, which builds the bundle and publishes it
  as a dated GitHub release (`mac-bundle-YYYY.MM.DD`, suffixed with `.2`,
  `.3`, … for further builds that day). `bin/setup.sh` downloads and applies
  the latest release via `gh`; the bundle's `install.sh` can also be run
  manually from an unpacked release after the repo has been cloned.
- The Linux desktop (sway, waybar, dunst, fuzzel) comes from `dnf`.
- Secrets are not managed. Add `sops-nix` or `agenix` as a flake input and a
  module in `common.nix` when needed.

## Formatting and checks

Run these before committing:

```
nix fmt
nix flake check
```

`nix fmt` formats Nix and shell files with treefmt (nixfmt and shfmt). `nix flake check` verifies formatting and builds the host's activation package.

## Editing

- User package: add to `home.packages` in `common.nix`, or to the host file if
  only that machine needs it.
- Program with a home-manager module: use `programs.<x>` or `services.<x>`
  rather than linking a file.
- Static file: put it under `files/` and reference it from `xdg.configFile`
  (for `~/.config`) or `home.file` (for `$HOME`).
- Third machine: add `home/jam-<name>.nix`, add it to `flake.nix` (and restore
  per-system outputs if it is a different platform).
- Update pi: change `version` and the `src.hash` / `modelData.hash` /
  `npmDepsHash` fields in `pkgs/pi-coding-agent.nix` (steps are in the file
  header). Ready-made hashes can be copied from nixos-unstable's copy.
- Add an Emacs package: add it to `programs.emacs.extraPackages` in
  `home/common.nix`; to pin one to a specific revision, define it in
  `pkgs/emacs/default.nix` and include it there.
