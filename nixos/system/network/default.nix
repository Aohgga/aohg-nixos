# Legion 主机：services/network.nix
{
  config,
  lib,
  pkgs,
  mihomoPkg,
  ...
}:
{
  programs.resolvconf.enable = true;

  programs.resolvconf.settings = lib.mkForce {
    interface_order = [
      "lo"
      "lo[0-9]"
    ];
    resolv_conf = "/run/resolvconf/resolv.conf";
    libc_restart = false;
  };

  environment.etc."resolv.conf".source = "/run/resolvconf/resolv.conf";

  services.networkmanager.enable = true;

  services.mihomo = {
    enable = true;
    package = mihomoPkg;
    dataDir = "/var/lib/private/mihomo";
    configFile = "/run/agenix/mihomo-config";
  };

  # 旧 systemd 配置的 networking.proxy；现在由框架 proxy 模块下发到
  # login shell 与 pam_env（图形会话）。
  networking.proxy = {
    default = "http://127.0.0.1:7890";
    allProxy = "socks5://127.0.0.1:7890";
    noProxy = "127.0.0.1,localhost,::1,192.168.0.0/16";
  };

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22
      53317
    ]
    ++ lib.optional (config.dinit.services ? jellyfin) 8096;
    allowedUDPPorts = [
      68
      546
      53317
    ];
  };
  # 原 networking.nix + proxy.nix 的持久化条目。
  aohg.persistence.system.directories = [
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/private/mihomo"
  ];
}
