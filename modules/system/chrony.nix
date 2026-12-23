# 通用 chrony 配置接口；配置由 dinit 的 chrony 服务读取。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.chrony;
in
{
  options.aohg.chrony.configFile = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = "chrony 配置文件。";
  };

  config =
    { services.chrony.configFile = cfg.configFile; };
}
