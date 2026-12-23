# mihomo 代理服务。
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
    # mihomo TUN 需要 /dev/net/tun；内核模块必须随服务加载。
    boot.kernelModules = [ "tun" ];

    dinit.tmpfiles.rules = [
      "d ${cfg.dataDir} 0700 root root -"
      "d /dev/net 0755 root root -"
      "c /dev/net/tun 0666 root root - 10:200"
    ];

    aohg.persistence.system.directories = [
      cfg.dataDir
    ];

    dinit.services.mihomo = {
      type = "process";
      command =
        "${cfg.package}/bin/mihomo -d ${cfg.dataDir} -f ${cfg.configFile}"
        + lib.optionalString (cfg.extraArgs != [ ]) " ${lib.escapeShellArgs cfg.extraArgs}";
      depends-on = [ "tmpfiles" ];
      waits-for = [ "NetworkManager" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
