# Legion 的 dinit + DeepSeek Harness 网页 UI，用于现场诊断。
# 服务定义在根模块 services/dsh，主机 profile 这里只传参。
{
  config,
  lib,
  modules,
  ...
}:
{
  imports = [
    ../default.nix
  ];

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
