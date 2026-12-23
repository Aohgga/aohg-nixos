# 通用内核模块黑名单/extraConfig 接口。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.hardware.modprobe;
in
{
  options.aohg.hardware.modprobe = {
    blacklist = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
  };

  config =
    {
      programs.modprobe.blacklist = cfg.blacklist;
      programs.modprobe.extraConfig = cfg.extraConfig;
    };
}
