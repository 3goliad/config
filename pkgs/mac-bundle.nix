# Self-contained artifact for the work Mac, where Nix is unavailable.
#
# The output is a gzipped tarball containing:
#   - dotfiles/         files installed directly into $HOME
#   - config/           files installed into $XDG_CONFIG_HOME (default ~/.config)
#   - bin/              scripts installed into ~/.local/bin
#   - local-elpa/       local package.el archive: one <name>-<version>.tar per
#                       Emacs package (sources only) plus archive-contents
#   - fonts/            the custom Iosevka TTFs
#   - Brewfile          Homebrew packages/casks for the Mac
#   - install.sh        portable installer script
#
# Generated files (ghostty/config, git/ignore, .gitconfig, .profile,
# local-elpa) come from the home-manager configuration. install.sh creates
# ~/.config/emacs as a symlink to the config repo instead of shipping it.
#
# Everything is data or source, so this builds on the Linux host without any
# macOS toolchain and contains no /nix/store references.
{
  pkgs,
  programs,
}:
let
  inherit (pkgs) lib;
  epkgs = pkgs.emacsPackagesFor pkgs.emacs;

  # Same serialization home-manager uses for programs.ghostty.settings.
  ghosttyFormat = pkgs.formats.keyValue {
    listsAsDuplicateKeys = true;
    mkKeyValue = lib.generators.mkKeyValueDefault { } " = ";
  };
  ghosttyConfig = ghosttyFormat.generate "ghostty-config" programs.ghostty.settings;

  # Top-level Emacs packages from home/common.nix (plus the locally pinned
  # package from pkgs/emacs).
  roots = import ./emacs/packages.nix { inherit pkgs epkgs; };

  # Follow packageRequires so transitive elisp dependencies ship too.
  emacsPackages = map (item: item.pkg) (
    builtins.genericClosure {
      startSet = map (p: {
        key = p.drvPath;
        pkg = p;
      }) roots;
      operator =
        item:
        map (d: {
          key = d.drvPath;
          pkg = d;
        }) (builtins.filter (d: builtins.isAttrs d && d ? drvPath) (item.pkg.packageRequires or [ ]));
    }
  );

  stagePkg =
    p:
    let
      name = p.pname or p.ename or "package";
      version = p.version or "0";
    in
    ''
      # All packages built with melpaBuild/elpaBuild should have this layout
      elpa="${p}/share/emacs/site-lisp/elpa"
      dest="$TMPDIR/archive-src/${name}-${version}"
      mkdir -p "$dest"
      cp -a "$elpa"/*/. "$dest/"
      # Make the dir writable so we can delete the platform-specific files
      chmod -R u+w "$dest"
      find "$dest" -type f \( -name '*.elc' -o -name '*.eln' -o -name '*-autoloads.el' \) -delete
      tar -C "$TMPDIR/archive-src" --sort=name --mtime='UTC 1970-01-01' \
        --owner=0 --group=0 --numeric-owner \
        -cf "$stage/local-elpa/${name}-${version}.tar" "${name}-${version}"
    '';

  iosevkaCustom = pkgs.callPackage ./iosevka-custom.nix { };
  envVars = import ../home/env-vars.nix { lib = pkgs.lib; };
  # Mac-specific git identity on top of the shared settings from common.nix.
  macGitconfig = pkgs.writeText "gitconfig" (
    lib.generators.toGitINI (
      lib.recursiveUpdate programs.git.settings {
        user.email = "javier.maldonado@gartner.com";
        github.user = "jmaldona_gartner";
      }
    )
  );
  gitignore = pkgs.writeText "gitignore" (lib.concatStringsSep "\n" programs.git.ignores + "\n");
  macProfile = pkgs.writeText "profile" (
    envVars.renderProfile { COLIMA_HOME = "$HOME/.config/colima"; }
  );
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "jam-mac-bundle";
  version = "1";

  # Keep shipped shebangs and files exactly as authored. patchShebangs would
  # otherwise rewrite install.sh's /usr/bin/env bash to a Nix store path.
  dontFixup = true;
  nativeBuildInputs = with pkgs; [
    gnutar
    gzip
    emacs
  ];

  buildCommand = ''
    set -euo pipefail
    stage="$TMPDIR/stage"
    mkdir -p "$stage"/{dotfiles,config,bin,fonts,local-elpa} \
      "$stage/config/ghostty" "$stage/config/git" "$TMPDIR/archive-src"

    for f in bash_profile bashrc shrc zshenv zshrc; do
      cp ${../files}/"$f" "$stage/dotfiles/.$f"
    done
    cp -a ${../files}/config/. "$stage/config/"
    chmod -R u+w "$stage/config"
    rm -rf "$stage/config/emacs"
    cp -a ${../files}/local/bin/. "$stage/bin/"
    chmod -R u+w "$stage/bin"
    cp -a ${../mac/files}/colima "$stage/config/colima"
    cp -a ${../mac/files}/local/bin/. "$stage/bin/"
    chmod -R u+w "$stage/dotfiles" "$stage/config" "$stage/bin"

    cp ${macProfile} "$stage/dotfiles/.profile"
    cp ${../mac/Brewfile} "$stage/Brewfile"
    cp ${ghosttyConfig} "$stage/config/ghostty/config"
    chmod u+w "$stage/config/ghostty/config"
    printf '\ncommand = /opt/homebrew/bin/bash -l\n' >> "$stage/config/ghostty/config"
    cp ${macGitconfig} "$stage/dotfiles/.gitconfig"
    cp ${gitignore} "$stage/config/git/ignore"
    install -m 0755 ${../mac/install.sh} "$stage/install.sh"

    ${lib.concatMapStringsSep "\n" stagePkg emacsPackages}

    emacs --batch -Q -l ${./emacs/archive-contents.el} \
      -- "$TMPDIR/archive-src" "$stage/local-elpa/archive-contents"

    cp ${iosevkaCustom}/share/fonts/truetype/*.ttf "$stage/fonts/"

    # Fail loudly if any shipped file references a Nix store path that exists
    # in this build's inputs. (Upstream sources such as nix-mode legitimately
    # mention example store paths in comments, so only real references count.)
    leaks=0
    while IFS= read -r -d "" f; do
      while IFS= read -r path; do
        if [ -e "$path" ]; then
          echo "$f: $path" >&2
          leaks=1
        fi
      done < <(grep -aoE '/nix/store/[0-9a-z]{32}-[A-Za-z0-9._+-]+' "$f" | sort -u)
    done < <(find "$stage" -type f -print0)
    if [ "$leaks" -ne 0 ]; then
      echo "Nix store path leaked into bundle" >&2
      exit 1
    fi

    # Normalize permissions so unpacking on the Mac gives writable files.
    chmod -R u+rwX "$stage"

    tar -C "$stage" --sort=name --mtime='UTC 1970-01-01' \
      --owner=0 --group=0 --numeric-owner -czf "$out" .
  '';
}
