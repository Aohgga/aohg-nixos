# 本仓库通用服务：媒体、mouselook、数据盘 XDG 目录、RTC 时间。
{ ... }:
{
  imports = [
    ./hwclock.nix
    ./jellyfin.nix
    ./mouselook.nix
    ./xdg-data-dirs.nix
  ];
}
