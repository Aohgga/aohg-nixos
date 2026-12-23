# Mech 的 dinit + DeepSeek Harness 网页 UI。
# 服务定义在根模块 services/dsh，主机 profile 这里只传参。
{
  config,
  lib,
  dshPkg,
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
    package = dshPkg;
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
  dinit.services.dsh-web.options = "no-new-privs";
}
