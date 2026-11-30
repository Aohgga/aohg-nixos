{ inputs, ... }:
{
  nixpkgs.overlays = [ inputs.aohg-pkgs.overlays.default ];
}
