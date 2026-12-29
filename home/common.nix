# Shared configuration applied to every host.
#
# This file owns packages, fonts, git, and every static config file that is
# identical across machines. Host-specific differences live in the per-host
# modules (jam-linux.nix / jam-mac.nix), which `imports` this file.
{ pkgs, lib, ... }:
{
  home.username = "jam";
  home.homeDirectory =
    if pkgs.stdenv.hostPlatform.isDarwin then "/Users/jam" else "/home/jam";

  # Set this to the home-manager release you start on, then never change it.
  home.stateVersion = "25.05";

  # Prefer XDG paths everywhere; keeps $HOME tidy and matches the layout the
  # git config, ghostty, etc. already expect.
  xdg.enable = true;

  # ------------------------------------------- packages + fonts (single list)
  # User-level CLI tools. These replace the dnf/brew install script for the
  # things that don't need to be system-level. Language runtimes (node,
  # python, ruff, uv, ty, ...) are still provided by mise for now via the
  # shipped mise config files; they migrate to Nix later.
  #
  # The Nerd Font used by sway/waybar/fuzzel is declared here so it's no longer
  # a manual per-host step. Resolved defensively so a missing attr on a given
  # nixpkgs pin doesn't break evaluation (it just installs nothing). The
  # custom "Iosevka Custom" / "Iosevka Custom Term Slab" used by Emacs and
  # Ghostty is a personal build, NOT in nixpkgs — install it manually into
  # ~/.local/share/fonts (or a per-host module) for now.
  fonts.fontconfig.enable = true;
  home.packages =
    with pkgs;
    [
      neovim
      ripgrep
      fd
      fzf
      jq
      gh
      bat
      eza
      tree
      unzip
      gnumake
      stylua # nvim's Lua formatter (checked by :checkhealth)
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      # Linux-only user packages go here.
    ]
    ++ (let bigBlue = (pkgs.nerd-fonts or { }).big-blue-terminal or null;
        in lib.optional (bigBlue != null) bigBlue);

  # --------------------------------------------------------------------- git
  programs.git = {
    enable = true;
    userName = "Javier Maldonado";
    ignores = [ ".DS_Store" ];
    extraConfig = {
      help.autocorrect = 15;
      commit.verbose = true;
      init.defaultBranch = "main";
      rebase.autoSquash = true;
      push.autoSetupRemote = true;
    };
  };

  # ----------------------------------------------- shell rc files (verbatim)
  # The bash/zsh rc files carry a lot of imperative logic (brew shellenv,
  # completion sourcing, mise activation, aws/k8s helper functions). Rather
  # than partially translate them into `programs.bash`/`programs.zsh` options
  # (which would risk diverging from current behavior), they are shipped
  # verbatim, exactly as chezmoi did. Convert them to modules incrementally
  # later.
  home.file.".bash_profile".source = ../files/bash_profile;
  home.file.".bashrc".source = ../files/bashrc;
  home.file.".zshenv".source = ../files/zshenv;
  home.file.".zshrc".source = ../files/zshrc;
  home.file.".editorconfig".source = ../files/editorconfig;

  # ~/.profile is rendered (the original was a chezmoi template with a
  # Linux-only line).
  home.file.".profile".text =
    ''
      #!/bin/sh
      export PATH="$HOME/bin:$HOME/.local/bin:$PATH"
      export EDITOR=nvim
      export TERMINAL=ghostty
      export SHELL=/bin/bash
    ''
    + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
      export _JAVA_AWT_WM_NONREPARENTING=1
    ''
    + ''

      # Force ty to remember that I use uv
      export TY_UV=1
    '';

  # systemd user environment (mirrors ~/.profile, like the chezmoi setup did).
  xdg.configFile."environment.d/10-dot_profile.conf".source =
    ../files/environment.d/10-dot_profile.conf;

  # --------------------------------------------------------- static dotfiles
  # Programs that home-manager has no first-class module for (or where the
  # module wouldn't add value) are shipped as verbatim files via xdg.configFile
  # / home.file. Each of these is a symlink into the Nix store (immutable,
  # rollback-able). Writable app state is redirected where needed (Emacs).

  xdg.configFile."git/gitignore".source = ../files/config/git/gitignore;

  xdg.configFile."nvim".source = ../files/config/nvim;
  xdg.configFile."emacs".source = ../files/config/emacs;

  # Ghostty config is rendered (darwin adds a command line for login bash).
  xdg.configFile."ghostty/config".text =
    ''
      theme = "Flexoki Dark"
      font-family = "Iosevka Custom Term Slab"
      font-size = 20
      window-padding-x = 2
      window-padding-y = 2
      window-padding-balance = true
      window-padding-color = extend
      window-inherit-working-directory = false
    ''
    + lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
      command = "/opt/homebrew/bin/bash -l"
    '';

  # Linux desktop (ignored on macOS since these dirs won't be read there).
  xdg.configFile."sway/config".source = ../files/config/sway/config;
  xdg.configFile."waybar/config.jsonc".source = ../files/config/waybar/config.jsonc;
  xdg.configFile."waybar/style.css".source = ../files/config/waybar/style.css;
  xdg.configFile."dunst/dunstrc".source = ../files/config/dunst/dunstrc;
  xdg.configFile."fuzzel/fuzzel.ini".source = ../files/config/fuzzel/fuzzel.ini;

  xdg.configFile."containers/containers.conf".source =
    ../files/config/containers/containers.conf;

  xdg.configFile."yamllint/config".source = ../files/config/yamllint/config;
  xdg.configFile."yamllint/.dir-locals.el".source =
    ../files/config/yamllint/.dir-locals.el;

  # mise (still the source of language runtimes for now).
  xdg.configFile."mise/config.toml".source = ../files/config/mise/config.toml;

  # uv base config; the work host overrides this with uv-work.toml
  # (mkDefault lets the per-host assignment win without a conflict).
  xdg.configFile."uv/uv.toml".source = lib.mkDefault ../files/config/uv/uv.toml;

  # Colima (macOS container VM). Read-only; Colima mostly reads this.
  home.file.".colima".source = ../files/colima;

  # Personal scripts in ~/.local/bin. Each is managed individually (rather
  # than symlinking the whole dir) so ~/.local/bin stays a real, writable
  # directory you can drop unmanaged scripts into.
  home.file.".local/bin/aims-sync".source = ../files/local/bin/aims-sync;
  home.file.".local/bin/aims-sync".executable = true;
  home.file.".local/bin/aws-profiles".source = ../files/local/bin/aws-profiles;
  home.file.".local/bin/aws-profiles".executable = true;
  home.file.".local/bin/devcontainer-enter".source = ../files/local/bin/devcontainer-enter;
  home.file.".local/bin/devcontainer-enter".executable = true;
  home.file.".local/bin/eks-kubeconfigs".source = ../files/local/bin/eks-kubeconfigs;
  home.file.".local/bin/eks-kubeconfigs".executable = true;
  home.file.".local/bin/emacs".source = ../files/local/bin/emacs;
  home.file.".local/bin/emacs".executable = true;
  home.file.".local/bin/gnome-light-dark-mode".source = ../files/local/bin/gnome-light-dark-mode;
  home.file.".local/bin/gnome-light-dark-mode".executable = true;
  home.file.".local/bin/macos-dump-certificates".source = ../files/local/bin/macos-dump-certificates;
  home.file.".local/bin/macos-dump-certificates".executable = true;
  home.file.".local/bin/sway-input".source = ../files/local/bin/sway-input;
  home.file.".local/bin/sway-input".executable = true;
  home.file.".local/bin/xdg-desktop-entries-list".source = ../files/local/bin/xdg-desktop-entries-list;
  home.file.".local/bin/xdg-desktop-entries-list".executable = true;

  # --------------------------------------------------------- pi agent seed
  # pi (the coding agent) reads and *writes* settings.json, so it can't live
  # in the read-only store. Instead seed it once into ~/.pi/agent from the
  # committed defaults, leaving pi free to update it afterwards.
  home.activation.seedPi =
    let
      piModelsSrc = ../files/pi/agent/models.json;
      piSettingsSrc = ../files/pi/agent/settings.json;
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD mkdir -p "$HOME/.pi/agent"
      if [ ! -e "$HOME/.pi/agent/models.json" ]; then
        $DRY_RUN_CMD cp "${piModelsSrc}" "$HOME/.pi/agent/models.json"
        $VERBOSE_ARG echo "seeded ~/.pi/agent/models.json"
      fi
      if [ ! -e "$HOME/.pi/agent/settings.json" ]; then
        $DRY_RUN_CMD cp "${piSettingsSrc}" "$HOME/.pi/agent/settings.json"
        $VERBOSE_ARG echo "seeded ~/.pi/agent/settings.json"
      fi
    '';

  # ----------------------------------------------------- emacs state seed
  # Seed custom.el in the writable state dir from the committed defaults on
  # first run, so `(load custom-file 'noerror)` picks up the existing
  # customizations. Emacs can then overwrite it freely.
  home.activation.seedEmacsState =
    let emacsCustomSrc = ../files/config/emacs/custom.el; in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD mkdir -p "$HOME/.local/state/emacs"
      if [ ! -e "$HOME/.local/state/emacs/custom.el" ]; then
        $DRY_RUN_CMD cp "${emacsCustomSrc}" "$HOME/.local/state/emacs/custom.el"
        $VERBOSE_ARG echo "seeded ~/.local/state/emacs/custom.el"
      fi
    '';

  # ----------------------------------------------------------- garbage col
  # The store grows forever by default. Keep the last 30 days of generations.
  # `nix.package` is required by home-manager to generate nix.conf; it adds a
  # Nix to the user profile (the system-installed daemon stays in charge of
  # the store itself).
  nix.package = pkgs.nix;
  nix.gc = {
    automatic = true;
    frequency = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.settings.auto-optimise-store = true;
}
