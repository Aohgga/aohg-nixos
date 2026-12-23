# Mech 的仅控制台首次启动变体。
{ lib, ... }:
{
  imports = [ ../default.nix ];

  services.greetd.enable = lib.mkForce false;
  services.dinit-health.enable = lib.mkForce false;
  aohg.desktop.input.healthCheck.enable = lib.mkForce false;
  programs.plymouth.enable = lib.mkForce false;
  dinit.initrd.plymouth = lib.mkForce false;
  dinit.turnstile.enable = lib.mkForce false;
  programs.umbriel.enable = lib.mkForce false;
  services.getty.ttys = lib.mkForce [
    "tty1"
    "tty2"
    "tty3"
    "tty4"
    "tty5"
    "tty6"
  ];
}
