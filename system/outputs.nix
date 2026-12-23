# Outputs for the Legion dinit system, in the same shape aohg-nixos uses
# (`nixosConfigurations.<host>`) but built with the dinit framework's
# dinit system through profiles/system.nix.
sources:
let
  mkSystem = profile: import ./profiles/system.nix { inherit profile; };

  dsh = mkSystem ../hosts/Legion/profiles/desktop.nix;
  console = mkSystem ../hosts/Legion/profiles/console.nix;
  mech = mkSystem ../hosts/Mech/profiles/desktop.nix;
  mech-console = mkSystem ../hosts/Mech/profiles/console.nix;
  tablet = import ./profiles/system.nix {
    profile = ../hosts/tb321fu/profiles/desktop.nix;
    system = "aarch64-linux";
  };
in
{
  nixosConfigurations = {
    Legion = dsh.sys;
    Mech = mech.sys;
    tb321fu = tablet.sys;
  };

  packages.aarch64-linux.tb321fu = tablet.bootFiles;

  packages.x86_64-linux = {
    legion = dsh.bootFiles;
    legion-console = console.bootFiles;
    mech = mech.bootFiles;
    mech-console = mech-console.bootFiles;
  };
}
