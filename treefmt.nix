{ lib, ... }:
{
  projectRootFile = "flake.nix";
  programs.nixfmt.enable = true;
  programs.shfmt.enable = true;
  # Match the shell formatting in the repo (4 spaces, case indent, binary next line).
  settings.formatter.shfmt.options = lib.mkAfter [
    "-i"
    "4"
    "-bn"
    "-ci"
    "-s"
  ];
}
