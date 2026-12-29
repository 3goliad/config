{ pkgs, epkgs }:

{
  # This is the revision previously pinned in init.el with package-vc.
  vertico-posframe = epkgs.trivialBuild {
    pname = "vertico-posframe";
    version = "0.9.2";
    src = pkgs.fetchFromGitHub {
      owner = "tumashu";
      repo = "vertico-posframe";
      rev = "bc0d9caf16ecf48605a3f156b8cc559c51959b15";
      hash = "sha256-CQjYSS8qkUDFkkkVQGamRSI/BcPBo3qTwfFFQ2xszFE=";
    };
    packageRequires = [
      epkgs.vertico
      epkgs.posframe
    ];
  };
}
