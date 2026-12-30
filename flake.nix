{
  description = "Jam's home-manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      treefmt-nix,
      ...
    }@inputs:
    let
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      hosts = {
        x86_64-linux = "jam@fedora";
        aarch64-darwin = "jmaldona@L2JNR761CM";
      };
      mkHome =
        { system, module }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "github-copilot-cli" ];
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [ module ];
        };
      treefmtEval = system: treefmt-nix.lib.evalModule nixpkgs.legacyPackages.${system} ./treefmt.nix;
    in
    {
      formatter = nixpkgs.lib.genAttrs systems (system: (treefmtEval system).config.build.wrapper);

      checks = nixpkgs.lib.genAttrs systems (system: {
        formatting = (treefmtEval system).config.build.check self;
        home-configuration = self.homeConfigurations.${hosts.${system}}.activationPackage;
      });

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

      # Platform-neutral tarball for the work Mac, where Nix is unavailable.
      packages.x86_64-linux.mac-bundle = import ./pkgs/mac-bundle.nix {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
      };
    };
}
