{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.networking.wireless.iwd;

  ini = pkgs.formats.ini { };

  isNetworkManagerBackend =
    config.networking.networkmanager.enable
    && config.networking.networkmanager.wifi.backend == "iwd";

  defaults = lib.optionalAttrs isNetworkManagerBackend {
    DriverQuirks.DefaultInterface = "?*";
  };

  configFile = ini.generate "main.conf" (lib.recursiveUpdate defaults cfg.settings);

  iwdStart = pkgs.writeShellScript "iwd-start" ''
    for candidate in \
      "${cfg.package}/libexec/iwd" \
      "${cfg.package}/sbin/iwd" \
      "${cfg.package}/bin/iwd"
    do
      if [ -x "$candidate" ]; then
        exec "$candidate"
      fi
    done
    echo "iwd executable not found" >&2
    exit 1
  '';
in
{
  options.networking.wireless.iwd = {
    enable = lib.mkEnableOption "iwd";

    package = lib.mkPackageOption pkgs "iwd" { };

    settings = lib.mkOption {
      type = ini.type;
      default = { };
      example = {
        Settings.AutoConnect = true;
        Network = {
          EnableIPv6 = true;
          RoutePriorityOffset = 300;
        };
      };
      description = "Options passed to iwd.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.etc."iwd/${configFile.name}".source = configFile;

    environment.systemPackages = [ cfg.package ];
    services.dbus.packages = [ cfg.package ];

    boot.kernelModules = [ "pkcs8_key_parser" ];

    dinit.services.iwd = {
      type = "process";
      command = iwdStart;
      depends-on = [
        "dbusd"
        "tmpfiles"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
