# 通用 PAM 环境变量接口：由 dinit 的框架选项落盘。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.pam.environment;
  envType = lib.types.attrsOf (
    lib.types.submodule {
      options =
        let
          atom = lib.types.oneOf [
            lib.types.int
            lib.types.str
            lib.types.path
          ];
          optionType = lib.types.nullOr (lib.types.coercedTo atom lib.singleton (lib.types.listOf atom));
          toStr = v: if lib.isPath v then "${v}" else toString v;
        in
        {
          default = lib.mkOption {
            type = optionType;
            default = null;
            apply = v: if v == null then null else lib.concatMapStringsSep ":" toStr v;
          };
          override = lib.mkOption {
            type = optionType;
            default = null;
            apply = v: if v == null then null else lib.concatMapStringsSep ":" toStr v;
          };
        };
    }
  );
in
{
  options.aohg.pam.environment = lib.mkOption {
    type = envType;
    default = { };
    description = "通过 pam_env 设置的环境变量。";
  };

  config =
    { security.pam.environment = cfg; };
}
