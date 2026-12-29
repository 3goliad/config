# Custom Iosevka fonts built from the committed build plan.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  buildPlan = builtins.readFile ../files/iosevka/private-build-plans.toml;
  families = [
    "Custom"
    "CustomTerm"
    "CustomSlab"
    "CustomTermSlab"
  ];
  # Limit each Iosevka build to 8 parallel jobs (~16 GiB RAM peak) so it
  # doesn't exhaust memory on machines with more cores than RAM.
  mkIosevka =
    set:
    (pkgs.iosevka.override {
      privateBuildPlan = buildPlan;
      inherit set;
    }).overrideAttrs
      (old: {
        NIX_BUILD_CORES = "8";
        buildPhase = lib.replaceStrings [ "$NIX_BUILD_CORES" ] [ "8" ] old.buildPhase;
      });
  iosevkaPackages = map mkIosevka families;

  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
in
{
  # Linux's fontconfig can consume the fonts directly from the Nix profile
  # (fonts.fontconfig.enable is set in jam-linux.nix).
  home.packages = lib.optionals isLinux iosevkaPackages;

  # macOS/CoreText does not use fontconfig, so link the built TTFs into
  # ~/Library/Fonts.
  home.activation.installIosevkaFonts = lib.mkIf isDarwin (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD mkdir -p "$HOME/Library/Fonts"
      for dir in ${lib.concatStringsSep " " iosevkaPackages}; do
        for f in "$dir"/share/fonts/truetype/*.ttf; do
          $DRY_RUN_CMD ln -sfn "$f" "$HOME/Library/Fonts/$(basename "$f")"
        done
      done
    ''
  );
}
