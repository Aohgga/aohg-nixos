# 共享：system/core.nix —— 只声明启用的服务，native 服务定义在框架模块里。
{ ... }:
{
  services.dbus.enable = true;
  services.polkit.enable = true;
  services.elogind.enable = true;
  services.accounts-daemon.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
}
