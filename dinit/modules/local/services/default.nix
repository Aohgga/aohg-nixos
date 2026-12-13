# 本仓库自定义服务：媒体、输入、网络接口、数据盘 XDG 目录、RTC 时间。
{ ... }:
{
  imports = [
    ./hwclock.nix
    ./jellyfin.nix
    ./mouselook.nix
    ./vboxnet0.nix
    ./xdg-data-dirs.nix
  ];
}
