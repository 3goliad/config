# Custom Iosevka families (used by Emacs and Ghostty), built from
# files/iosevka/private-build-plans.toml.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  buildPlan = builtins.readFile ../files/iosevka/private-build-plans.toml;
  families = [
    "IosevkaCustom"
    "IosevkaCustomTerm"
    "IosevkaCustomSlab"
    "IosevkaCustomTermSlab"
  ];

  # Build all four families in one derivation, one family at a time with 8
  # jobs each (~16 GiB RAM peak). Separate derivations let Nix build them
  # concurrently and exhaust memory.
  iosevkaCustom =
    (pkgs.iosevka.override {
      privateBuildPlan = buildPlan;
      set = "Custom";
    }).overrideAttrs
      (old: {
        pname = "iosevka-custom";
        name = "iosevka-custom";
        NIX_BUILD_CORES = "8";
        enableParallelBuilding = false;
        buildPhase = ''
          export HOME=$TMPDIR
          runHook preBuild
          mkdir -p "$TMPDIR/fonts"
          for family in ${lib.concatStringsSep " " families}; do
            npm run build --no-update-notifier --targets "ttf::$family" -- --jCmd=8 --verbosity=9 | cat
            cp dist/"$family"/TTF/*.ttf "$TMPDIR/fonts/"
          done
          runHook postBuild
        '';
        installPhase = ''
          runHook preInstall
          fontdir="$out/share/fonts/truetype"
          install -d "$fontdir"
          install "$TMPDIR/fonts"/*.ttf "$fontdir"
          runHook postInstall
        '';
      });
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
