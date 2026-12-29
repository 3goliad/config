# config

Declarative home-manager configuration, replacing `chezmoi`/`mise` for the
user-level parts of my machines. Managed with [home-manager][hm] on top of
[Nix flakes][nix].

Two hosts, one flake:

- `jam@fedora` — personal Linux laptop (x86_64-linux)
- `jmaldona@L2JNR761CM` — work macOS machine (aarch64-darwin)

## Layout

```
config/
├── flake.nix              inputs + the two homeConfigurations
├── home/
│   ├── common.nix         shared: packages, fonts, git, all static dotfiles
│   ├── jam-linux.nix      personal git identity, no work tooling
│   └── jam-mac.nix        work identity, Artifactory indexes, mise work profile
├── files/                 verbatim files sourced by xdg.configFile / home.file
│   ├── bash_profile, bashrc, zshenv, zshrc, editorconfig   → $HOME
│   ├── environment.d/      → ~/.config/environment.d
│   ├── config/
│   │   ├── git/gitignore, nvim/, emacs/, ghostty/(rendered),
│   │   ├── sway/, waybar/, dunst/, fuzzel/   (Linux desktop)
│   │   ├── containers/, yamllint/
│   │   ├── mise/, uv/
│   ├── colima/             → ~/.colima
│   ├── local/bin/          → ~/.local/bin   (personal scripts)
│   └── pi/agent/           seed for ~/.pi/agent (writable, not managed)
└── bin/setup.sh           idempotent bootstrap (curl | sh)
```

## Bootstrap

On any machine (fresh or existing):

```
curl -fsSL https://raw.githubusercontent.com/3goliad/config/main/bin/setup.sh | sh
```

The script installs Nix (if missing), enables flakes, clones this repo to
`~/config`, installs `home-manager`, and runs
`home-manager switch --flake ~/config#<host> --backup`.

`--backup` renames any pre-existing file that's in the way to `<name>.backup`,
so this is safe to run over a machine that still has chezmoi applied. Review
the `*.backup` files afterwards and delete them.

To re-apply after editing config:

```
home-manager switch --flake ~/config#jam@fedora          # or jmaldona@L2JNR761CM
```

## What's managed, and how

- **Packages & fonts** — `home.packages` in `common.nix`. Replaces the
  dnf/brew install script for user-level CLI tools. Language runtimes
  (node, python, ruff, uv, ty, …) still come from **mise** for now, via the
  shipped `files/config/mise/` configs; they migrate to Nix later.
- **git** — `programs.git` module. Identity (email, github user) and the
  `gh` credential helper differ per host.
- **Shell rc files** (`bashrc`, `zshenv`, `zshrc`, `bash_profile`) — shipped
  **verbatim** via `home.file`, because they carry a lot of imperative logic
  (brew shellenv, completions, mise activation, aws/k8s helpers). Convert to
  `programs.bash`/`programs.zsh` modules incrementally.
- **Static dotfiles** (nvim, sway, waybar, dunst, fuzzel, ghostty,
  containers, yamllint, editorconfig, env.d, bin scripts, colima, mise, uv) —
  verbatim via `xdg.configFile` / `home.file`. Immutable symlinks into the
  Nix store; rollback-able. Emacs is linked to the working tree so its config
  remains editable.

## Writable state (read-only store caveat)

Files home-manager manages are immutable. A few apps write to their config
dir, so they're handled specially:

- **Emacs** (`~/.config/emacs` is a mutable out-of-store symlink to
  `~/config/files/config/emacs` so edits go straight into the repo):
  `early-init.el` still redirects disposable writable state
  (`package-user-dir` / elpa, `recentf`, `savehist`, autosaves) to
  `~/.local/state/emacs`. `custom.el` remains in the repo-backed config dir.
- **pi agent** reads *and writes* `~/.pi/agent/{models,settings}.json`, so
  those are **seeded** into `~/.pi/agent` by an activation script (not
  managed as symlinks). pi can update them freely.
- **Colima** (`~/.colima`) is shipped read-only; Colima mostly reads it. If
  it needs to rewrite its config, stop managing it here.
- **nvim `vim.pack`** lock file is intentionally **not** shipped — `init.lua`
  pins plugin versions inline via `version =`, and nvim recreates the lock
  file itself. (If `vim.pack.add` can't write the lock, plugins still load
  from the version specs; make `~/.config/nvim/nvim-pack-lock.json`
  writable later if you want it tracked.)

## Known limitations / not yet migrated

- Language runtimes still on mise (see above).
- GUI apps on macOS still on `brew cask` / `mas`.
- Desktop environment (sway, waybar, dunst, fuzzel) stays system-level via
  `dnf` on non-NixOS — home-manager can't install system services here.
- The custom **"Iosevka Custom" / "Iosevka Custom Term Slab"** fonts used by
  Emacs and Ghostty are built from the committed
  `files/iosevka/private-build-plans.toml` via `home/fonts.nix`. On Linux
  they are exposed through fontconfig; on macOS they are linked into
  `~/Library/Fonts`. BigBlue, used for the Linux UI, is Linux-only.
- No secrets management yet. When needed, add `sops-nix` or `agenix` as a
  flake input + a module in `common.nix`.

## Editing

- Add a user package → `home.packages` in `common.nix` (or the host file if
  it's host-specific).
- Configure a program home-manager has a module for → use the module
  (`programs.<x>` / `services.<x>`) instead of `xdg.configFile` when you can.
- Add an arbitrary file → drop it under `files/` and reference it with
  `xdg.configFile` (for `~/.config`) or `home.file` (for `$HOME`).
- Add a third host → a new `home/jam-<name>.nix` that `imports` `common.nix`,
  plus a `homeConfigurations` entry in `flake.nix`.

[hm]: https://nix-community.github.io/home-manager/
[nix]: https://nixos.org/manual/nix/stable/command-ref/new-cli/nix3-flake.html
