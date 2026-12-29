# Shared configuration applied to every host.
#
# This file owns packages, fonts, git, and every static config file that is
# identical across machines. Host-specific differences live in the per-host
# modules (jam-linux.nix / jam-mac.nix), which `imports` this file.
{
  config,
  pkgs,
  lib,
  ...
}:

# Where this repository is checked out on every host. It lives under
# ~/.config so home-manager finds it by convention; keep it in sync with
# CONFIG_DIR in bin/setup.sh. Only mkOutOfStoreSymlink targets (Emacs) need an
# absolute path, and those are created at activation time: a wrong value here
# silently produces a dangling ~/.config/emacs symlink.
let
  repoRoot = "${config.xdg.configHome}/home-manager";
in
{
  imports = [ ./hm-profile-add.nix ];

  # Set this to the home-manager release you start on, then never change it.
  home.stateVersion = "26.11";

  # Prefer XDG paths everywhere; keeps $HOME tidy and matches the layout the
  # git config, ghostty, etc. already expect.
  xdg.enable = true;

  # ------------------------------------------- packages + fonts (single list)
  # User-level CLI tools. These replace the dnf/brew install script for the
  # things that don't need to be system-level. Language runtimes and dev
  # tools (node, python, ruff, uv, ty, formatters, ...) are global packages;
  # nix-direnv handles per-project versions.
  #
  # The custom Iosevka families used by Emacs and Ghostty are built from
  # files/iosevka/private-build-plans.toml in home/fonts.nix. Linux-specific
  # fonts (BigBlue) and fontconfig setup live in jam-linux.nix.
  home.packages =
    with pkgs;
    [
      neovim
      ripgrep
      fd
      fzf
      jq
      nodejs_26
      python315
      ruff
      uv
      ty
      shfmt
      prettier
      rassumfrassum
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      # Linux-only user packages go here.
    ];

  # nix-direnv caches project devShells; per-project versions live in the
  # project's flake/shell.nix plus an .envrc.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableGitIntegration = true;
    silent = true;
  };

  # --------------------------------------------------------------------- git
  programs.git = {
    enable = true;
    ignores = [ ".DS_Store" ];
    settings = {
      user.name = "Javier Maldonado";
      help.autocorrect = 15;
      commit.verbose = true;
      init.defaultBranch = "main";
      rebase.autoSquash = true;
      push.autoSetupRemote = true;
    };
  };

  # ----------------------------------------------- shell rc files (verbatim)
  # The bash/zsh rc files carry a lot of imperative logic (brew shellenv,
  # completion sourcing, aws/k8s helper functions). Rather
  # than partially translate them into `programs.bash`/`programs.zsh` options
  # (which would risk diverging from current behavior), they are shipped
  # verbatim, exactly as chezmoi did. Convert them to modules incrementally
  # later.
  home.file.".bash_profile".source = ../files/bash_profile;
  home.file.".bashrc".source = ../files/bashrc;
  home.file.".zshenv".source = ../files/zshenv;
  home.file.".zshrc".source = ../files/zshrc;

  editorconfig = {
    enable = true;
    settings."*.sh" = {
      indent_style = "space";
      indent_size = 4;
      simplify = true;
      binary_next_line = true;
      case_indent = true;
    };
  };

  # ~/.profile is rendered (the original was a chezmoi template with a
  # Linux-only line).
  home.file.".profile".text = ''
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
  # / home.file. Most are symlinks into the Nix store (immutable,
  # rollback-able); Emacs is an explicit out-of-store exception so it can be
  # edited in place.

  xdg.configFile."nvim".source = ../files/config/nvim;
  # Emacs config stays mutable so changes made in ~/.config/emacs go straight
  # into the repo (link to the working tree instead of the read-only Nix store).
  xdg.configFile."emacs".source =
    config.lib.file.mkOutOfStoreSymlink "${repoRoot}/files/config/emacs";

  # Ghostty config (darwin adds a command line for login bash).
  programs.ghostty = {
    enable = true;
    package = null;
    systemd.enable = false;
    settings = {
      theme = "Flexoki Dark";
      "font-family" = "Iosevka Custom Term Slab";
      "font-size" = 20;
      "window-padding-x" = 2;
      "window-padding-y" = 2;
      "window-padding-balance" = true;
      "window-padding-color" = "extend";
      "window-inherit-working-directory" = false;
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      command = "/opt/homebrew/bin/bash -l";
    };
  };

  xdg.configFile."containers/containers.conf".source = ../files/config/containers/containers.conf;

  xdg.configFile."yamllint/config".source = ../files/config/yamllint/config;
  xdg.configFile."yamllint/.dir-locals.el".source = ../files/config/yamllint/.dir-locals.el;

  # uv base config; the work host adds its Artifactory settings in jam-mac.nix.
  programs.uv = {
    enable = true;
    package = null;
    settings."system-certs" = true;
  };

  # Shared personal scripts in ~/.local/bin. Platform-specific scripts live
  # in scripts-linux.nix / scripts-mac.nix. Each is managed individually
  # (rather than symlinking the whole dir) so ~/.local/bin stays a real,
  # writable directory you can drop unmanaged scripts into.
  home.file.".local/bin/devcontainer-enter".source = ../files/local/bin/devcontainer-enter;
  home.file.".local/bin/devcontainer-enter".executable = true;

  # --------------------------------------------------------------- emacs
  # Emacs comes from Nixpkgs (31.1) with packages from Nixpkgs and pinned
  # package definitions in pkgs/emacs. Local Elisp lives in user-lisp/ under
  # files/config/emacs and is byte-compiled by Emacs itself.
  programs.emacs = {
    enable = true;
    package = pkgs.emacs;
    extraPackages =
      epkgs:
      let
        local = import ../pkgs/emacs {
          inherit pkgs epkgs;
        };
      in
      (with epkgs; [
        smartparens
        vertico
        orderless
        marginalia
        consult
        embark
        embark-consult
        corfu
        transient
        magit
        forge
        diff-hl
        ghostel
        highlight-quoted
        exec-path-from-shell
        flexoki-themes
        groovy-mode
        jenkinsfile-mode
        apheleia
        agent-shell
        evil
        evil-keypad
        evil-collection
        evil-ghostel
        meow
        meow-tree-sitter
      ])
      ++ builtins.attrValues local;
  };

  # ------------------------------------------------------------- pi agent
  # Pi writes settings.json itself, so keep it mutable while merging the
  # declared settings on activation (no one-time seeding).
  #
  # The package is vendored in pkgs/pi-coding-agent.nix because nixos-26.11
  # ships a pi old enough that its bundled OpenRouter model catalog is missing
  # current models. Only this package is overridden; everything else in
  # home.packages still comes from the pinned nixpkgs.
  programs.pi-coding-agent = {
    enable = true;
    package = pkgs.callPackage ../pkgs/pi-coding-agent.nix { };
    mutableSettings = true;
    settings = {
      hideThinkingBlock = true;
      defaultProvider = "openrouter";
      defaultModel = "deepseek/deepseek-v4.1-flash-1214";
      enableInstallTelemetry = false;
      theme = "dark";
      defaultThinkingLevel = "medium";
    };
  };

  # ----------------------------------------------------------- garbage col
  # The store grows forever by default. Keep the last 30 days of generations.
  # `nix.package` is required by home-manager to generate nix.conf; it adds a
  # Nix to the user profile (the system-installed daemon stays in charge of
  # the store itself).
  nix.package = pkgs.nix;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 90d";
  };
  # temporarily disabled
  # nix.settings.auto-optimise-store = true;
}
