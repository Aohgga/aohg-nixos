{ lib, pkgs, ... }:
{
  imports = [
    ./persistence.nix
    ./activation.nix
  ];

  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  programs.plymouth.enable = true;

  # 平板关闭 ppd，只由 tuned-ppd 提供性能档位。
  services.openssh.settings.PasswordAuthentication = lib.mkForce true;
  boot.loader.enable = true;
  boot.loader.uki.enable = lib.mkForce false;
  boot.loader.timeout = lib.mkForce 5;

  # 由 Nix home 接管；.local 保留为运行时数据，不做覆盖。
  aohg.home.excludePaths = [ ".local" ];

  # NetworkManager 的 hotspot 模式需要 dnsmasq 在服务 PATH 中。
  environment.systemPackages = [
    pkgs.agenix
    pkgs.dnsmasq
  ];
}
