# Mech 主机入口（dinit）。
{
  config,
  lib,
  ...
}:
{
  imports = [
    ../../modules/default.nix
    ./apps
    ./desktop
    ./hardware
    ./system
  ];

  networking.hostName = "Mech";

  # DeepSeek Harness 网页 UI，服务定义在根模块 services/dsh。
  services.dsh-web = {
    enable = true;
    dinit-health.enable = true;
    profile = "nix-aohg";
    environment = lib.optionalAttrs (config.networking.proxy.default != null) {
      HTTP_PROXY = config.networking.proxy.default;
      HTTPS_PROXY = config.networking.proxy.default;
    };
  };

  dinit.cgroups."system/dsh-web" = {
    memoryMax = "4G";
    memoryHigh = "3G";
    pidsMax = 2048;
    oomGroup = true;
  };
  dinit.services.dsh-web."run-in-cgroup" = "/system/dsh-web";
}
