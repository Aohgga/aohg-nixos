# 通用 tmpfiles 接口：dinit 用 dinit.tmpfiles。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.tmpfiles;
in
{
  options.aohg.tmpfiles.rules = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "临时文件和目录规则。";
  };

  config =
    { dinit.tmpfiles.rules = cfg.rules; };
}
