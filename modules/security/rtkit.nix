# 官方 security.rtkit 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.security.rtkit;
in
{
  options.security.rtkit = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable the RealtimeKit system service, which hands
        out realtime scheduling priority to user processes on
        demand.
      '';
    };

    package = lib.mkPackageOption pkgs "rtkit" { };

    args = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Command-line options for `rtkit-daemon`.";
      example = [
        "--our-realtime-priority=29"
        "--max-realtime-priority=28"
      ];
    };
  };

  config = lib.mkIf cfg.enable {
    security.polkit.enable = true;

    environment.systemPackages = [ cfg.package ];

    services.dbus.packages = [ cfg.package ];

    users.users.rtkit = {
      isSystemUser = true;
      group = "rtkit";
      description = "RealtimeKit daemon";
    };
    users.groups.rtkit = { };
  };
}
