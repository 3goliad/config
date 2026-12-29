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
}
