# TB321FU 平板 host（dinit）。
{
  config,
  lib,
  pkgs,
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

  networking.hostName = "tb321fu";

  # DeepSeek Harness 网页 UI，服务定义在根模块 services/dsh。
  services.dsh-web = {
    enable = true;
    dinit-health.enable = true;
    package = pkgs.dsh-web;
    profile = "nix-web";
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
