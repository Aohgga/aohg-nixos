# 启动清单（Mech console profile 的覆盖），由
# hosts/Mech/profiles/console.nix 引入。
{ lib, ... }:
{
  services.greetd.enable = lib.mkForce false;
  services.dinit-health.enable = lib.mkForce false;
  aohg.desktop.input.healthCheck.enable = lib.mkForce false;
  programs.plymouth.enable = lib.mkForce false;
  dinit.initrd.plymouth = false;
}
