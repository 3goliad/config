# macOS-only and work-specific personal scripts in ~/.local/bin.
# The work-only scripts are included here because the work Mac is currently
# the only work host; move them to a separate work module if another work
# machine is added.
{ pkgs, ... }:
{
  home.file.".local/bin/emacs".source = ../files/local/bin/emacs;
  home.file.".local/bin/emacs".executable = true;
  home.file.".local/bin/macos-dump-certificates".source =
    ../files/local/bin/macos-dump-certificates;
  home.file.".local/bin/macos-dump-certificates".executable = true;

  # Work-specific scripts.
  home.file.".local/bin/aims-sync".source = ../files/local/bin/aims-sync;
  home.file.".local/bin/aims-sync".executable = true;
  home.file.".local/bin/aws-profiles".source = ../files/local/bin/aws-profiles;
  home.file.".local/bin/aws-profiles".executable = true;
  home.file.".local/bin/eks-kubeconfigs".source =
    ../files/local/bin/eks-kubeconfigs;
  home.file.".local/bin/eks-kubeconfigs".executable = true;
}
