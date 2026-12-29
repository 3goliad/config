{
  description = "Jam's home-manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, home-manager, ... }@inputs:
    let
      # Build a home-manager configuration for one host.
      mkHome =
        { system, module }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate =
              pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "github-copilot-cli" ];
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [ module ];
        };
    in
    {
      homeConfigurations = {
        "jam@fedora" = mkHome {
          system = "x86_64-linux";
          module = ./home/jam-linux.nix;
        };
        "jmaldona@L2JNR761CM" = mkHome {
          system = "aarch64-darwin";
          module = ./home/jam-mac.nix;
        };
      };
    };
}
