# Mech 的 dinit + DeepSeek Harness 网页 UI。
# 服务定义是框架模块 services.dsh-web；enable 在 config/startup/dsh.nix，这里只传参。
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
    ../../../config/startup/dsh.nix
    modules.dsh-web
  ];

  services.dsh-web = {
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
    aohg.persistence.home.directories = [
      ".dsh"
    ];
}
