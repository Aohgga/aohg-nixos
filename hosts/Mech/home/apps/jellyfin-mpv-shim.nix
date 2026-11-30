# 用户模块。
{ osConfig, pkgs, ... }:
{
  packages = [ pkgs.jellyfin-mpv-shim ];

  # jellyfin-mpv-shim 只读自己的 mpv.conf，没有系统级目录，所以复制一份共用的设置。
  xdg.config.files."jellyfin-mpv-shim/mpv.conf".text =
    builtins.readFile ../../../../config/mpv/mpv.conf;
}
