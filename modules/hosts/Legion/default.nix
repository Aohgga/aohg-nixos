# Legion host aspect：host 专属 nixos 功能由这里 include。
{ den, ... }:
{
  den.aspects.Legion = {
    includes = [
      den.aspects.base

      den.aspects.LegionAudio
      den.aspects.LegionBluetooth
      den.aspects.LegionBoot
      den.aspects.LegionGraphics
      den.aspects.LegionGreeter
      den.aspects.LegionHardware
      den.aspects.LegionImpermanence
      den.aspects.LegionJellyfin
      den.aspects.LegionSwayimg

      den.aspects.desktop

      den.aspects.steam

      # 键盘控制指针：触控板难用时用
      den.aspects.ydotool
    ];

    nixos = { ... }:
      {
        networking.hostName = "Legion";
        system.stateVersion = "26.05";
      };
  };
}
