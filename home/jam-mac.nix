# Work macOS machine.
{
  config,
  pkgs,
  ...
}:
{
  imports = [
    ./common.nix
    ./fonts.nix
    ./scripts-mac.nix
  ];

  home.username = "jmaldona";
  home.homeDirectory = "/Users/jmaldona";

  # Colima itself stays system-installed; only its config files are managed
  # here, under ~/.config via COLIMA_HOME.
  home.sessionVariables.COLIMA_HOME = "${config.xdg.configHome}/colima";
  xdg.configFile."colima/default/colima.yaml".source = ../files/colima/default/colima.yaml;
  xdg.configFile."colima/_templates/default.yaml".source = ../files/colima/_templates/default.yaml;

  programs.git.settings.user.email = "javier.maldonado@gartner.com";
  programs.git.settings.github.user = "jmaldona_gartner";

  # Work-only CLI tools.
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

  # Other GUI apps stay on brew cask/mas; Emacs.app and Ghostty.app are
  # copied into ~/Applications/Home Manager Apps by targets.darwin.copyApps.
}
