# Work macOS machine.
#
# This is the "work" machine: Gartner git identity, Artifactory indexes, the
# mise work tooling profile, and the uv work index.
{ config, pkgs, lib, ... }:
{
  imports = [ ./common.nix ./fonts.nix ./scripts-mac.nix ];

  home.username = "jmaldona";
  home.homeDirectory = "/Users/jmaldona";

  # Colima (macOS container VM) using the XDG config directory. Colima is
  # still system-installed; only its config files are managed here.
  home.sessionVariables.COLIMA_HOME = "${config.xdg.configHome}/colima";
  xdg.configFile."colima/default/colima.yaml".source =
    ../files/colima/default/colima.yaml;
  xdg.configFile."colima/_templates/default.yaml".source =
    ../files/colima/_templates/default.yaml;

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

  # Work tooling (kubectl, helm, argocd, opentofu, etc.).
  home.packages = with pkgs; [
    kubectl
    kubernetes-helm
    argocd
    fluxcd
    kustomize
    stern
    opentofu
    tofu-ls
    tfctl
    yq-go
    kubeconform
    pre-commit
    yamllint
    github-copilot-cli
  ];

  # mise work tooling profile (kubectl, helm, argocd, opentofu, etc.).
  xdg.configFile."mise/conf.d/work.toml".source =
    ../files/config/mise/conf.d/work.toml;

  # uv with the Artifactory PyPI index.
  programs.uv.settings = {
    "publish-url" = "https://artifactory.cloudservicesdev.aws.gartner.com/artifactory/api/pypi/pypi";
    index = [
      {
        default = true;
        name = "jfrog-pypi";
        url = "https://artifactory.cloudservicesdev.aws.gartner.com/artifactory/api/pypi/pypi/simple";
      }
    ];
  };

  # Note: GUI apps stay on `brew cask`/`mas` for now; Nix handles user-level
  # CLI tools only. (If you want Nix-installed apps in Launchpad later,
  # wire up `targets.darwin.*` or nix-darwin.)
}
