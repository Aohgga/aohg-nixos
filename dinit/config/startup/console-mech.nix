# 启动清单（Mech console profile 的覆盖），由
# hosts/Mech/profiles/console.nix 引入。
{ lib, ... }:
{
  services.greetd.enable = lib.mkForce false;
  services.dinit-health.enable = lib.mkForce false;
  aohg.desktop.input.healthCheck.enable = lib.mkForce false;
  programs.plymouth.enable = lib.mkForce false;
  dinit.initrd.plymouth = lib.mkForce false;
  dinit.turnstile.enable = lib.mkForce false;
  programs.umbriel.enable = lib.mkForce false;
  # Mech 的 greeter 配置把 tty1 留给 greetd；console 变体没有 greetd，
  # 要恢复 tty1 的 getty 登录。
  services.getty.ttys = lib.mkForce [
    "tty1"
    "tty2"
    "tty3"
    "tty4"
    "tty5"
    "tty6"
  ];
}
