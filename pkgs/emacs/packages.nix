# Emacs packages installed by the home configuration and shipped (as upstream
# source) in the macOS bundle. Pinned local definitions live in ./default.nix.
{ pkgs, epkgs }:
let
  local = import ./. { inherit pkgs epkgs; };
in
(with epkgs; [
  smartparens
  vertico
  orderless
  marginalia
  consult
  embark
  embark-consult
  corfu
  transient
  magit
  forge
  diff-hl
  ghostel
  highlight-quoted
  exec-path-from-shell
  flexoki-themes
  groovy-mode
  jenkinsfile-mode
  apheleia
  agent-shell
  evil
  evil-keypad
  evil-collection
  evil-ghostel
  meow
  meow-tree-sitter
  nix-mode
  envrc
])
++ builtins.attrValues local
