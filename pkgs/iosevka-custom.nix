# Custom Iosevka families (used by Emacs and Ghostty), built from
# files/iosevka/private-build-plans.toml.
#
# Kept separate from home/common.nix so the macOS bundle can include the same
# TTFs without importing the home-manager module.
{ lib, iosevka }:
let
  buildPlan = builtins.readFile ../files/iosevka/private-build-plans.toml;
  families = [
    "IosevkaCustom"
    "IosevkaCustomTerm"
    "IosevkaCustomSlab"
    "IosevkaCustomTermSlab"
  ];
in
# Build all four families in one derivation, one family at a time with 8
# jobs each (~16 GiB RAM peak). Separate derivations let Nix build them
# concurrently and exhaust memory.
(iosevka.override {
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
  })
