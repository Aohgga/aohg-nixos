# 启动清单（Legion console profile 的覆盖），由
# hosts/Legion/profiles/console.nix 引入。
{ lib, ... }:
{
  services.greetd.enable = lib.mkForce false;
  services.dinit-health.enable = lib.mkForce false;
  aohg.desktop.input.healthCheck.enable = lib.mkForce false;
  dinit.turnstile.enable = lib.mkForce false;
  programs.umbriel.enable = lib.mkForce false;
}
