# Legion：ydotool/ydotoold 配置。
{ ... }:
{
  programs.ydotool.enable = true;
  hardware.uinput.enable = true;
  users.users.aohg.extraGroups = [ "ydotool" ];
}
