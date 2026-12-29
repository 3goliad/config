# macOS-only and work-specific scripts. The work scripts live here because
# the work Mac is currently the only work host; split them out if another work
# machine is added.
{ ... }:
{
  home.file.".local/bin/macos-dump-certificates".source = ../files/local/bin/macos-dump-certificates;
  home.file.".local/bin/macos-dump-certificates".executable = true;

  home.file.".local/bin/aims-sync".source = ../files/local/bin/aims-sync;
  home.file.".local/bin/aims-sync".executable = true;
  home.file.".local/bin/aws-profiles".source = ../files/local/bin/aws-profiles;
  home.file.".local/bin/aws-profiles".executable = true;
  home.file.".local/bin/eks-kubeconfigs".source = ../files/local/bin/eks-kubeconfigs;
  home.file.".local/bin/eks-kubeconfigs".executable = true;
}
