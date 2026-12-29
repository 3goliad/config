# Personal Linux laptop.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  bigBlue = (pkgs.nerd-fonts or { }).big-blue-terminal or null;
in
{
  imports = [
    ./common.nix
    ./fonts.nix
    ./scripts-linux.nix
  ];

  home.username = "jam";
  home.homeDirectory = "/home/jam";

  # systemd user session environment for sway/fuzzel; graphical sessions do
  # not read ~/.profile or /etc/profile.d/nix.sh.
  systemd.user.sessionVariables = {
    PATH = "${config.home.homeDirectory}/.local/bin:${config.home.profileDirectory}/bin:/nix/var/nix/profiles/default/bin:\${PATH}";
    XDG_DATA_DIRS = "${config.home.profileDirectory}/share:/nix/var/nix/profiles/default/share:\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}";
    EDITOR = "nvim";
    TERMINAL = "ghostty";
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

  programs.git.settings.user.email = "3goliad@gmail.com";
  programs.git.settings.github.user = "3goliad";
}
