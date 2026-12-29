# Shared configuration imported by both host modules. Machine-specific
# settings belong in jam-linux.nix / jam-mac.nix.
{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [ ./hm-profile-add.nix ];

  # Set this to the home-manager release you start on, then never change it.
  home.stateVersion = "26.11";

  # Sets XDG_* variables so programs use ~/.config, ~/.cache, and
  # ~/.local/state.
  xdg.enable = true;

  # --------------------------------------------------------------- packages
  # Global CLI tools and runtimes; system-level packages still come from
  # dnf/brew.
  home.packages = with pkgs; [
    neovim
    ripgrep
    fd
    fzf
    jq
    gh
    git-lfs
    ranger
    tokei
    awscli2
    nodejs_26
    python315
    ruff
    uv
    ty
    shfmt
    prettier
    rassumfrassum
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
      # Leading empty entry clears helpers from lower-priority config files.
      credential."https://github.com".helper = [
        ""
        "${pkgs.gh}/bin/gh auth git-credential"
      ];
      credential."https://gist.github.com".helper = [
        ""
        "${pkgs.gh}/bin/gh auth git-credential"
      ];
    };
  };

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

  # ----------------------------------------------- shell rc files (verbatim)
  # Kept as plain files instead of programs.bash/zsh options to preserve the
  # existing shell setup verbatim (brew shellenv, completions, aws/k8s helpers).
  home.file.".bash_profile".source = ../files/bash_profile;
  home.file.".bashrc".source = ../files/bashrc;
  home.file.".zshenv".source = ../files/zshenv;
  home.file.".zshrc".source = ../files/zshrc;

  # Rendered inline because the Java AWT workaround is Linux-only.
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

  # systemd user session environment (graphical sessions don't read ~/.profile).
  xdg.configFile."environment.d/10-dot_profile.conf".source =
    ../files/environment.d/10-dot_profile.conf;

  # ------------------------------------------------- static config symlinks
  # No home-manager module covers these, so they are linked as plain files.
  xdg.configFile."nvim".source = ../files/config/nvim;
  xdg.configFile."containers/containers.conf".source = ../files/config/containers/containers.conf;
  xdg.configFile."yamllint/config".source = ../files/config/yamllint/config;
  xdg.configFile."yamllint/.dir-locals.el".source = ../files/config/yamllint/.dir-locals.el;

  # Nixpkgs' `ghostty` is Linux/GTK-only; macOS uses the official binary
  # bundle.
  programs.ghostty = {
    enable = true;
    package = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.ghostty-bin else pkgs.ghostty;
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

  # uv config only: the binary comes from home.packages. The work host adds
  # its Artifactory settings in jam-mac.nix.
  programs.uv = {
    enable = true;
    package = null;
    settings."system-certs" = true;
  };

  # Managed per-file rather than linking ~/.local/bin itself, so the directory
  # stays writable for unmanaged scripts. Platform-specific scripts live in
  # scripts-linux.nix / scripts-mac.nix.
  home.file.".local/bin/devcontainer-enter".source = ../files/local/bin/devcontainer-enter;
  home.file.".local/bin/devcontainer-enter".executable = true;

  # --------------------------------------------------------------- emacs
  # Nixpkgs Emacs plus packages from Nixpkgs and pinned definitions in
  # pkgs/emacs. Local Elisp under files/config/emacs/user-lisp is
  # byte-compiled in place by Emacs.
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

  # Link to the working tree so edits in ~/.config/emacs land in the repo
  # instead of the read-only store. Keep in sync with CONFIG_DIR in
  # bin/setup.sh; activation does not check that the target exists.
  xdg.configFile."emacs".source =
    config.lib.file.mkOutOfStoreSymlink "${config.xdg.configHome}/home-manager/files/config/emacs";

  # ------------------------------------------------------------- pi agent
  # mutableSettings merges the keys below into settings.json on every
  # activation while leaving the rest of the file, including pi's own writes,
  # intact. Package override rationale: pkgs/pi-coding-agent.nix.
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

  # ------------------------------------------------------ garbage collection
  # `nix.package` is required by home-manager to generate nix.conf; it adds a
  # Nix to the user profile while the system daemon still operates the store.
  nix.package = pkgs.nix;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 90d";
  };
  # nix.settings.auto-optimise-store = true;
}
