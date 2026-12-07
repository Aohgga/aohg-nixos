# Outputs for the Legion dinit system, in the same shape aohg-nixos uses
# (`nixosConfigurations.<host>`) but built with the dinit framework's
# dinit system through profiles/system.nix.
sources:
let
  mkSystem = profile: import ./profiles/system.nix { inherit profile; };

  dsh = mkSystem ./hosts/Legion/profiles/dsh.nix;
  console = mkSystem ./hosts/Legion/profiles/console.nix;
  mech = mkSystem ./hosts/Mech/profiles/dsh.nix;
  mech-console = mkSystem ./hosts/Mech/profiles/console.nix;
in
{
  nixosConfigurations = {
    Legion = dsh.sys;
    Mech = mech.sys;
  };

  packages.x86_64-linux = {
    legion = dsh.bootFiles;
    legion-console = console.bootFiles;
    mech = mech.bootFiles;
    mech-console = mech-console.bootFiles;
  };
}
