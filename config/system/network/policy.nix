# 网络共享策略：代理、mihomo 配置入口、防火墙端口和持久化路径。
# DNS/服务启动机制由 systemd/dinit 后端各自处理。
{ ... }:
{
  services.openssh.enable = true;
  services.mihomo.enable = true;
  networking.firewall.enable = true;
  # mihomo TUN 需要 /dev/net/tun；内核模块必须在启动时加载。
  boot.kernelModules = [ "tun" ];

  networking.proxy = {
    default = "http://127.0.0.1:7890";
    allProxy = "socks5://127.0.0.1:7890";
    noProxy = "127.0.0.1,localhost,::1,192.168.0.0/16";
  };

  services.mihomo = {
    configFile = "/run/agenix/mihomo-config";
  };

  networking.firewall = {
    allowedTCPPorts = [
      22
      53317
    ];
    allowedUDPPorts = [
      68
      546
      53317
    ];
  };

  aohg.persistence.system.directories = [
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/private/mihomo"
  ];
}
