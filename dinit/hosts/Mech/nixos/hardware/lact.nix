# Mech：lact 守护进程（services.lact 由框架模块提供）。
{ ... }:
{
  services.lact.enable = true;
    aohg.persistence.home.directories = [
      ".config/lact"
    ];
    aohg.persistence.system.directories = [
      "/etc/lact"
    ];
}
