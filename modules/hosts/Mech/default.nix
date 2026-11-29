# Mech host aspect：host 专属 nixos 功能由这里 include。
{ den, ... }:
{
  den.aspects.Mech = {
    includes = [
      den.aspects.base

      den.aspects.MechAudio
      den.aspects.MechBluetooth
      den.aspects.MechBoot
      den.aspects.MechFilesystem
      den.aspects.MechFonts
      den.aspects.MechGraphics
      den.aspects.MechGreeter
      den.aspects.MechHardware
      den.aspects.MechImpermanence
      den.aspects.MechLact

      den.aspects.desktop

      den.aspects.flatpak
      den.aspects.virtualisation
    ];

    nixos = { ... }:
      {
        networking.hostName = "Mech";
        system.stateVersion = "26.11";
      };
  };
}
