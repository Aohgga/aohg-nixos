# 共享：system/bluetooth.nix —— 只声明启用，服务定义在框架模块里。
{ ... }:
{
  services.bluetooth.enable = true;
}
