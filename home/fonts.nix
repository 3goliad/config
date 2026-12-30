# Custom Iosevka families (used by Emacs and Ghostty), built from
# files/iosevka/private-build-plans.toml.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  iosevkaCustom = pkgs.callPackage ../pkgs/iosevka-custom.nix { };
  iosevkaPackages = [ iosevkaCustom ];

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
