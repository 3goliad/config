# Cross-platform environment variable data and POSIX shell rendering.
{ lib }:
let
  # Exported in every shell we control, and in systemd user sessions.
  vars = {
    EDITOR = "nvim";
    TERMINAL = "ghostty";
    SHELL = "/bin/bash";
    TY_UV = "1";
  };

  # Prepended to PATH by the generated shell profile; $HOME stays literal so
  # it is expanded at runtime (and works in the macOS bundle too).
  shellPath = [
    "$HOME/bin"
    "$HOME/.local/bin"
  ];

  # Quote a value for a POSIX shell assignment, but keep $HOME expandable.
  shellValue =
    value: if lib.hasPrefix "$HOME" value then ''"${value}"'' else lib.escapeShellArg value;

  renderExports =
    attrs:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: value: "export ${name}=${shellValue value}") attrs
    );

  renderProfile = extraVars: ''
    #!/bin/sh
    # Generated from home/env-vars.nix; edit there instead of ~/.profile.

    path_prepend() {
        case ":$PATH:" in
            *":$1:"*) ;;
            *) PATH="$1:$PATH" ;;
        esac
    }
    # Calls are reversed because path_prepend prepends each entry.
    ${lib.concatMapStringsSep "\n" (p: "path_prepend ${shellValue p}") (lib.reverseList shellPath)}
    export PATH

    ${renderExports (vars // extraVars)}

    # Local corporate CA bundle (created on some machines).
    if [ -f "$HOME/.local/etc/ssl/cert.pem" ]; then
        export SSL_CERT_FILE="$HOME/.local/etc/ssl/cert.pem"
        export REQUESTS_CA_BUNDLE="$HOME/.local/etc/ssl/cert.pem"
        export NODE_EXTRA_CA_CERTS="$HOME/.local/etc/ssl/cert.pem"
    fi
  '';
in
{
  inherit vars shellPath renderProfile;
}
