# 网络共享策略：mihomo、代理、SSH 和基础防火墙端口。
# DNS/服务启动机制由 systemd/dinit 后端各自处理。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.mihomo ];

  services.mihomo = {
    enable = true;
    package = pkgs.mihomo;
    configFile = "/run/agenix/mihomo-config";
  };

  networking.proxy = {
    default = "http://127.0.0.1:7890";
    allProxy = "socks5://127.0.0.1:7890";
    noProxy = "127.0.0.1,localhost,::1,192.168.0.0/16";
  };

  services.openssh.enable = true;
  networking.firewall.enable = true;

  networking.firewall = {
    allowedTCPPorts = [
      22
    ];
    allowedUDPPorts = [
      68
      546
    ];
  };

  aohg.persistence.system.directories = [
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/private/mihomo"
  ];

}
