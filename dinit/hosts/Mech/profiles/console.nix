# Mech 的仅控制台首次启动变体（与 Legion 的那个相同）。
{ lib, ... }:
{
  imports = [ ../default.nix ];

  # 为首次仅控制台启动剥离图形栈
  dinit.services.greetd.enable = false;
  # console 变体没有 greetd/turnstiled，健康检查列表会必然 FAIL。
  services.dinit-health.enable = lib.mkForce false;
  dinit.services.plymouth = {
    enable = false;
  };
  dinit.initrd.plymouth = false;
}
