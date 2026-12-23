# 通用 polkit 规则接口。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.polkit;
in
{
  options.aohg.polkit.enable = lib.mkEnableOption "polkit";
  options.aohg.polkit.extraConfig = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Polkit 规则。";
  };

  config =
    {
      services.polkit.enable = cfg.enable;
      services.polkit.extraConfig = cfg.extraConfig;
    };
}
