# lact (Linux AMDGPU Control Tool) daemon.
#
# Upstream ships a systemd unit; this module runs the same daemon as a dinit
# service so hosts can just enable `services.lact.enable`.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.lact;
  configFormat = pkgs.formats.yaml { };
  configFile = configFormat.generate "lact-config.yaml" cfg.settings;
  # 官方模块用 systemd restartTriggers 在配置变化时重启 lactd；
  # dinit 侧把配置 derivation 放进启动脚本，使服务描述随配置变化而重启。
  lactStart = pkgs.writeShellScript "lact-start" ''
    # config: ${configFile}
    exec ${cfg.package}/bin/lact daemon
  '';
in
{
  options.services.lact = {
    enable = lib.mkEnableOption "the lact daemon (lactd)";

    package = lib.mkPackageOption pkgs "lact" { };

    settings = lib.mkOption {
      default = { };
      type = lib.types.submodule {
        freeformType = configFormat.type;
      };
      description = ''
        Settings for LACT, written to `/etc/lact/config.yaml`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    environment.etc."lact/config.yaml" = lib.mkIf (cfg.settings != { }) {
      source = configFile;
    };

    dinit.services.lactd = {
      type = "process";
      command = lactStart;
      depends-on = [
        "local-fs"
        "udev-settle"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.tmpfiles.rules = [
      "d /etc/lact 0755 root root -"
      "d /var/lib/lact 0755 root root -"
    ];
  };
}
