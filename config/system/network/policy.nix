# 网络共享策略：代理、mihomo 配置入口和基础防火墙端口。
# DNS/服务启动机制由 systemd/dinit 后端各自处理。
{ ... }:
{
  services.openssh.enable = true;
  services.mihomo.enable = true;
  networking.firewall.enable = true;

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
    ];
    allowedUDPPorts = [
      68
      546
    ];
  };

}
