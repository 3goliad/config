# Temporary workaround for Nix 2.35 deprecating `nix profile install`
# (warning: 'install' is a deprecated alias for 'add').
# Adapted from https://github.com/jakob1379/nix-config/pull/185, which tracks
# upstream https://github.com/nix-community/home-manager/pull/10320.
# Delete this module once home-manager's installPackages activation uses
# `add` upstream — evaluation will warn when that happens.
{ lib, options, ... }:

let
  upstream =
    (lib.findFirst
      (def: lib.hasSuffix "/modules/home-environment.nix" def.file && def.value ? installPackages)
      (throw "home-environment.nix no longer defines installPackages")
      options.home.activation.definitionsWithLocations
    ).value.installPackages;
  broken = "profile install";
in
{
  home.activation.installPackages =
    if lib.hasInfix broken upstream.data then
      lib.mkForce (
        upstream
        // {
          data =
            builtins.replaceStrings
              [ broken ]
              [
                "profile $(nix profile add --help &> /dev/null && echo add || echo install)"
              ]
              upstream.data;
        }
      )
    else
      lib.warn "home-manager uses nix profile add upstream: drop home/hm-profile-add.nix" (
        lib.mkIf false null
      );
}
