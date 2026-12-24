{ lib, pkgs, ... }:
{
  imports = [
    ./persistence.nix
  ];

  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  boot.plymouth.enable = true;

  # 平板关闭 ppd，只由 tuned-ppd 提供性能档位。
  services.openssh.settings.PasswordAuthentication = lib.mkForce true;
  # 平板使用 UFS 存储，smartd 找不到可监控的 SMART 设备，会以退出码 17
  # 反复失败，因此关闭该服务并不再把它列入健康检查。
  services.smartd.enable = lib.mkForce false;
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
