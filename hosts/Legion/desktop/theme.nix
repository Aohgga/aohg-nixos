# Legion：系统光标包与 Terminess 字体。
{ lib, pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.miku-cursors
    pkgs.nerd-fonts.terminess-ttf
  ];

  environment.variables.XCURSOR_THEME = lib.mkForce "miku-cursor-linux";
}
