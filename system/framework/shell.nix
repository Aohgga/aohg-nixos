{
  pkgs ? import (import ../../npins).nixpkgs.outPath { },
}:
pkgs.mkShellNoCC {
  packages = with pkgs; [
    nixfmt
    statix
    npins
  ];
}
