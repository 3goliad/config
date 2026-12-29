# Work macOS machine.
#
# This is the "work" machine: Gartner git identity, Artifactory indexes, the
# mise work tooling profile, and the uv work index.
{ pkgs, lib, ... }:
{
  imports = [ ./common.nix ./fonts.nix ./scripts-mac.nix ];

  home.username = "jmaldona";
  home.homeDirectory = "/Users/jmaldona";

  # Work git identity.
  programs.git.settings.user.email = "javier.maldonado@gartner.com";
  programs.git.settings.github.user = "jmaldona_gartner";
  # gh is in the Nix profile; Homebrew's gh at /opt/homebrew/bin is no longer
  # needed for the credential helper.
  programs.git.settings.credential."https://github.com".helper = [
    ""
    "${pkgs.gh}/bin/gh auth git-credential"
  ];
  programs.git.settings.credential."https://gist.github.com".helper = [
    ""
    "${pkgs.gh}/bin/gh auth git-credential"
  ];

  # mise work tooling profile (kubectl, helm, argocd, opentofu, etc.).
  xdg.configFile."mise/conf.d/work.toml".source =
    ../files/config/mise/conf.d/work.toml;

  # uv with the Artifactory PyPI index.
  xdg.configFile."uv/uv.toml".source = ../files/config/uv/uv-work.toml;

  # Note: GUI apps stay on `brew cask`/`mas` for now; Nix handles user-level
  # CLI tools only. (If you want Nix-installed apps in Launchpad later,
  # wire up `targets.darwin.*` or nix-darwin.)
}
