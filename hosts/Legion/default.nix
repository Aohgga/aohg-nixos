# Legion 主机入口（dinit）。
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

  networking.hostName = "Legion";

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
}
