# Legion 配置的首次启动变体：没有 greetd/turnstile/umbriel，也没有
# 图形会话，只有 dinit + tty1（以及用于串口控制台的 ttyS0）。
# 在启用桌面栈之前，用这个配置验证启动链和
# 文件系统布局。
{
  lib,
  modules,
  ...
}:
{
  imports = [
    ../default.nix
    modules.getty
  ];

  services.greetd.enable = lib.mkForce false;
  # console 变体没有 greetd/turnstiled，健康检查列表会必然 FAIL；这不是启动链的问题。
  services.dinit-health.enable = lib.mkForce false;
  dinit.turnstile.enable = lib.mkForce false;
  dinit.umbriel.enable = lib.mkForce false;

  services.getty.enable = true;
  services.getty.ttys = lib.mkForce [
    "tty1"
    "ttyS0"
  ];
}
