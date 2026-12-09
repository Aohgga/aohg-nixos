inputs:
let
  inherit (inputs.nixpkgs) lib;

  system = "x86_64-linux";

  mkHost =
    path:
    lib.nixosSystem {
      inherit system;
      specialArgs = { inherit inputs; };
      modules = [ path ];
    };
in
{
  nixosConfigurations = {
    Legion = mkHost ./hosts/Legion/default.nix;
    Mech = mkHost ./hosts/Mech/default.nix;
  };
}
