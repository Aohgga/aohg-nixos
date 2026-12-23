# Legion：ydotool/ydotoold 配置。
{ config, ... }:
{
  programs.ydotool.enable = true;
  hardware.uinput.enable = true;
  aohg.user.extraGroups = [ config.programs.ydotool.group ];
}
