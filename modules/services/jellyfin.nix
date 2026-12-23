# Jellyfin 通用服务：共享配置只写 aohg.services.jellyfin，由 dinit 启动。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    literalExpression
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optionalString
    types
    ;
  cfg = config.aohg.services.jellyfin;
in
{
  options.aohg.services.jellyfin = {
    enable = mkEnableOption "Jellyfin 媒体服务器";
    package = mkPackageOption pkgs "jellyfin" { };
    user = mkOption {
      type = types.str;
      default = "jellyfin";
      description = "运行服务的用户；保持默认时由模块创建系统用户。";
    };
    group = mkOption {
      type = types.str;
      default = "jellyfin";
      description = "服务用户的组；保持默认时由模块创建。";
    };
    dataDir = mkOption {
      type = types.str;
      default = "/var/lib/jellyfin";
      description = "数据目录，传给 `--datadir`。";
    };
    configDir = mkOption {
      type = types.str;
      default = "${cfg.dataDir}/config";
      defaultText = literalExpression ''"''${cfg.dataDir}/config"'';
      description = "配置目录，传给 `--configdir`。";
    };
    cacheDir = mkOption {
      type = types.str;
      default = "${cfg.dataDir}/cache";
      defaultText = literalExpression ''"''${cfg.dataDir}/cache"'';
      description = "缓存目录，传给 `--cachedir`。";
    };
    logDir = mkOption {
      type = types.str;
      default = "${cfg.dataDir}/log";
      defaultText = literalExpression ''"''${cfg.dataDir}/log"'';
      description = "日志目录，传给 `--logdir`。";
    };
    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "在防火墙放行 Jellyfin 的默认端口（8096/8920/1900/7359）。";
    };
    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "追加到 jellyfin 命令行的参数。";
    };
    dinit-health.enable = mkEnableOption "dinit health check for Jellyfin";
  };

  config =
    let
      command =
        "${lib.getExe cfg.package} --datadir ${cfg.dataDir} --configdir ${cfg.configDir} --cachedir ${cfg.cacheDir} --logdir ${cfg.logDir}"
        + optionalString (cfg.extraArgs != [ ]) " ${lib.escapeShellArgs cfg.extraArgs}";
    in
    lib.mkIf cfg.enable {
      services.dinit-health.services = mkIf cfg.dinit-health.enable [ "jellyfin" ];

      dinit.services.jellyfin = {
        type = "process";
        command = command;
        "run-as" = cfg.user;
        "working-dir" = cfg.dataDir;
        depends-on = [ "local-fs" ];
        restart = true;
      };

      users.users = mkIf (cfg.user == "jellyfin") {
        jellyfin = {
          inherit (cfg) group;
          isSystemUser = true;
        };
      };
      users.groups = mkIf (cfg.group == "jellyfin") {
        jellyfin = { };
      };
      networking.firewall = mkIf cfg.openFirewall {
        allowedTCPPorts = [
          8096
          8920
        ];
        allowedUDPPorts = [
          1900
          7359
        ];
      };
    };
}
