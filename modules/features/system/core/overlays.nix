{ inputs, den, ... }:
{
  flake-file.inputs.aohg-pkgs = {
    url = "github:Aohgga/aohg-pkgs";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.overlays = {
    nixos = {
      nixpkgs.overlays = [ inputs.aohg-pkgs.overlays.default ];
    };
  };
}
