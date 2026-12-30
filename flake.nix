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
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      treefmtEval = treefmt-nix.lib.evalModule pkgs ./treefmt.nix;
    in
    {
      formatter.${system} = treefmtEval.config.build.wrapper;

      checks.${system} = {
        formatting = treefmtEval.config.build.check self;
        home-configuration = self.homeConfigurations."jam@fedora".activationPackage;
      };

      homeConfigurations."jam@fedora" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = { inherit inputs; };
        modules = [ ./home/jam-linux.nix ];
      };

      # Platform-neutral tarball for the work Mac, where Nix is unavailable.
      packages.x86_64-linux.mac-bundle = import ./pkgs/mac-bundle.nix {
        inherit pkgs;
        ghosttySettings = self.homeConfigurations."jam@fedora".config.programs.ghostty.settings;
      };
    };
}
