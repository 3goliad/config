{ pkgs, epkgs }:

let
  # Keep test files out of the installed package builds.
  taskspacesSrc = pkgs.lib.cleanSourceWith {
    src = ./taskspaces;
    filter = path: _type: !(pkgs.lib.hasSuffix "-tests.el" (builtins.baseNameOf (toString path)));
  };
in
rec {
  hcl-ts-mode = epkgs.trivialBuild {
    pname = "hcl-ts-mode";
    version = "0.1";
    src = ./hcl-ts-mode;
  };

  opentofu-mode = epkgs.trivialBuild {
    pname = "opentofu-mode";
    version = "0.1";
    src = ./opentofu-mode;
    packageRequires = [ hcl-ts-mode ];
  };

  yamllint-flymake = epkgs.trivialBuild {
    pname = "yamllint-flymake";
    version = "0.1";
    src = ./yamllint-flymake;
  };

  markdownlint-cli2-flymake = epkgs.trivialBuild {
    pname = "markdownlint-cli2-flymake";
    version = "0.2";
    src = ./markdownlint-cli2-flymake;
  };

  taskspaces = epkgs.trivialBuild {
    pname = "taskspaces";
    version = "0.3";
    src = taskspacesSrc;
  };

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
