# Linux-only personal scripts in ~/.local/bin.
{ pkgs, ... }:
{
  home.file.".local/bin/gnome-light-dark-mode".source =
    ../files/local/bin/gnome-light-dark-mode;
  home.file.".local/bin/gnome-light-dark-mode".executable = true;
  home.file.".local/bin/sway-input".source = ../files/local/bin/sway-input;
  home.file.".local/bin/sway-input".executable = true;
  home.file.".local/bin/xdg-desktop-entries-list".source =
    ../files/local/bin/xdg-desktop-entries-list;
  home.file.".local/bin/xdg-desktop-entries-list".executable = true;
}
