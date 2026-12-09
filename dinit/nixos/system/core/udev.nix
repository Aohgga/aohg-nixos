# 每台机器都需要的共享 dinit 系统部分：udev。
# nix store 权限由框架 nix-daemon 模块处理。
{ ... }:
{
  services.udev.enable = true;
}
