# Personal Linux laptop.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  bigBlue = (pkgs.nerd-fonts or { }).big-blue-terminal or null;
  envVars = import ./env-vars.nix { inherit lib; };
in
{
  imports = [ ./common.nix ];

  home.username = "jam";
  home.homeDirectory = "/home/jam";

  # Enable compatibility with non-NixOS linux
  targets.genericLinux.enable = true;

  # systemd user session environment for sway/fuzzel; graphical sessions do
  # not read ~/.profile or /etc/profile.d/nix.sh.
  systemd.user.sessionVariables = envVars.vars // {
    PATH = lib.concatStringsSep ":" (
      map (lib.replaceStrings [ "$HOME" ] [ config.home.homeDirectory ]) envVars.shellPath
      ++ [
        "${config.home.profileDirectory}/bin"
        "/nix/var/nix/profiles/default/bin"
        "\${PATH}"
      ]
    );
    _JAVA_AWT_WM_NONREPARENTING = "1";
  };

  # Desktop environment binaries come from dnf; only config files are managed
  # here.
  xdg.configFile."sway/config".source = ../files/config/sway/config;
  xdg.configFile."waybar/config.jsonc".source = ../files/config/waybar/config.jsonc;
  xdg.configFile."waybar/style.css".source = ../files/config/waybar/style.css;
  xdg.configFile."dunst/dunstrc".source = ../files/config/dunst/dunstrc;
  xdg.configFile."fuzzel/fuzzel.ini".source = ../files/config/fuzzel/fuzzel.ini;

  # fontconfig exposes the custom Iosevka families from home.packages; BigBlue
  # is the Nerd Font used by sway/waybar/fuzzel.
  fonts.fontconfig.enable = true;

  # Linux-only CLI tools.
  home.packages =
    with pkgs;
    [
      btop
      ffmpeg
      pandoc
      yt-dlp
    ]
    ++ lib.optional (bigBlue != null) bigBlue;

  # Linux-only scripts.
  home.file.".local/bin/gnome-light-dark-mode".source = ../files/local/bin/gnome-light-dark-mode;
  home.file.".local/bin/gnome-light-dark-mode".executable = true;
  home.file.".local/bin/sway-input".source = ../files/local/bin/sway-input;
  home.file.".local/bin/sway-input".executable = true;
  home.file.".local/bin/xdg-desktop-entries-list".source =
    ../files/local/bin/xdg-desktop-entries-list;
  home.file.".local/bin/xdg-desktop-entries-list".executable = true;

  programs.git.settings.user.email = "3goliad@gmail.com";
  programs.git.settings.github.user = "3goliad";
}
