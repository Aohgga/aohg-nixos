{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.bluetooth;

  format = pkgs.formats.ini { };
in
{
  options.services.bluetooth = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [bluez](${pkgs.bluez.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.bluez;
      defaultText = lib.literalExpression "pkgs.bluez";
      description = ''
        The package to use for `bluez`.
      '';
    };

    debug = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable debug logging.
      '';
    };

    disabledPlugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Built-in Bluetooth plugins to disable.";
    };

    settings = lib.mkOption {
      inherit (format) type;
      default = { };
      description = ''
        `bluez` configuration. See [upstream documentation](https://github.com/bluez/bluez/blob/master/src/main.conf)
        for additional details.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.bluetooth.settings = {
      General = {
        ControllerMode = lib.mkDefault "dual";
      };

      Policy = {
        AutoEnable = lib.mkDefault true;
      };
    };

    environment.systemPackages = [ cfg.package ];
    environment.etc."bluetooth/main.conf".source = format.generate "main.conf" cfg.settings;

    services.dbus.packages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];
    dinit.tmpfiles.rules = [ "d /var/lib/bluetooth 0755 root root -" ];

    dinit.services.bluetoothd = {
      type = "process";
      command =
        "${cfg.package}/libexec/bluetooth/bluetoothd -f /etc/bluetooth/main.conf"
        + lib.optionalString (cfg.disabledPlugins != [ ])
          " --noplugin=${lib.concatStringsSep "," cfg.disabledPlugins}"
        + lib.optionalString cfg.debug " -d";
      depends-on = [ "dbusd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
