# Legion：ydotool/ydotoold 配置。
{ ... }:
{
  programs.ydotool.enable = true;
  hardware.uinput.enable = true;
  aohg.user.extraGroups = [ "ydotool" ];
}
