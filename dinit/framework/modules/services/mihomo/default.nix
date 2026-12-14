# mihomo 代理服务。
#
# 配置文件通常由 agenix 解密到 /run/agenix/，此时服务自动等待 agenix；
# 也可以把 configFile 指向普通路径。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.mihomo;
in
{
  options.services.mihomo = {
    enable = lib.mkEnableOption "mihomo proxy";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.mihomo;
      defaultText = lib.literalExpression "pkgs.mihomo";
      description = "Package providing `bin/mihomo`.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/private/mihomo";
      description = "Working/data directory passed to `-d`.";
    };

    configFile = lib.mkOption {
      type = lib.types.str;
      default = "/etc/mihomo/config.yaml";
      description = "Configuration file passed to `-f`.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra command-line arguments.";
    };
  };

  config = lib.mkIf cfg.enable {
    dinit.services.mihomo = {
      type = "process";
      command = "${cfg.package}/bin/mihomo -d ${cfg.dataDir} -f ${cfg.configFile}"
        + lib.optionalString (cfg.extraArgs != [ ]) " ${lib.escapeShellArgs cfg.extraArgs}";
      depends-on =
        [ "tmpfiles" ]
        ++ lib.optional (lib.hasPrefix "/run/agenix/" cfg.configFile) "agenix";
      waits-for = [ "NetworkManager" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
