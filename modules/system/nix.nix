# 通用 Nix daemon 配置接口；由 dinit 的 nix-daemon 服务读取。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.nix;
in
{
  options.aohg.nix = {
    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Nix daemon settings。";
    };
    extraOptions = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "额外的 nix.conf 配置行。";
    };
  };

  config =
    {
      services.nix-daemon.settings = cfg.settings;
      services.nix-daemon.extraOptions = cfg.extraOptions;
    };
}
