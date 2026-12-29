{
  description = "Jam's home-manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-25.05";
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
          pkgs = nixpkgs.legacyPackages.${system};
          extraSpecialArgs = { inherit inputs; };
          modules = [ module ];
        };
    in
    {
      homeConfigurations = {
        "jam@linuxbook" = mkHome {
          system = "x86_64-linux";
          module = ./home/jam-linux.nix;
        };
        "jam@workbook" = mkHome {
          system = "aarch64-darwin";
          module = ./home/jam-mac.nix;
        };
      };
    };
}
