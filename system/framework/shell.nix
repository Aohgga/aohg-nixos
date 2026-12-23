{
  pkgs ? import (import ../../.tack).nixpkgs.outPath { },
}:
pkgs.mkShellNoCC {
  packages = with pkgs; [
    nixfmt
    statix
    tack
  ];
}
