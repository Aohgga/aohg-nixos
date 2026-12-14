# Legion 配置的首次启动变体：没有 greetd/turnstile/umbriel，也没有
# 图形会话，只有 dinit + tty1（以及用于串口控制台的 ttyS0）。
# 在启用桌面栈之前，用这个配置验证启动链和
# 文件系统布局。
{
  lib,
  ...
}:
{
  imports = [
    ../default.nix
    ../../../config/startup/console-legion.nix
  ];

  services.getty.ttys = lib.mkForce [
    "tty1"
    "ttyS0"
  ];
}
