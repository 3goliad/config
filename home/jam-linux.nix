# Personal Linux laptop.
#
# This is the "home" machine: personal git identity, no work tooling.
{ pkgs, lib, ... }:
{
  imports = [ ./common.nix ./fonts.nix ./scripts-linux.nix ];

  home.username = "jam";
  home.homeDirectory = "/home/jam";

  # Workstation-only user packages (things that make sense on the laptop but
  # not on a headless box). The desktop environment itself (sway, waybar,
  # dunst, fuzzel) stays system-level via dnf on non-NixOS, since home-manager
  # can't install system services here.
  # Linux desktop fontconfig setup and the Nerd Font used by
  # sway/waybar/fuzzel.
  fonts.fontconfig.enable = true;
  home.packages = with pkgs; [
    # (add Linux-only user packages here as the migration grows)
  ] ++ (let bigBlue = (pkgs.nerd-fonts or { }).big-blue-terminal or null;
       in lib.optional (bigBlue != null) bigBlue);

  # Personal git identity.
  programs.git.settings.user.email = "3goliad@gmail.com";
  programs.git.settings.github.user = "3goliad";

  # `gh` lives in the Nix profile on both hosts, so the credential helper
  # points there rather than at the Homebrew path.
  programs.git.settings.credential."https://github.com".helper = [
    ""
    "${pkgs.gh}/bin/gh auth git-credential"
  ];
  programs.git.settings.credential."https://gist.github.com".helper = [
    ""
    "${pkgs.gh}/bin/gh auth git-credential"
  ];
}
