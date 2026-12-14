# 启动清单（Legion 专属），由 hosts/Legion/default.nix 引入。
{ ... }:
{
  programs.ydotool.enable = true;
  aohg.services.mouselook.enable = true;
  aohg.services.jellyfin.enable = true;
  aohg.services.xdg-data-dirs.enable = true;
}
