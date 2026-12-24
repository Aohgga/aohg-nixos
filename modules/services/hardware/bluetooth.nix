# 官方 hardware.bluetooth 环境的 dinit 版；服务实现复用本地 services.bluetooth。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.bluetooth;
  cfgFmt = pkgs.formats.ini { };

  defaults = {
    General.ControllerMode = "dual";
    Policy.AutoEnable = cfg.powerOnBoot;
  };
in
{
  imports = [
    (lib.mkRenamedOptionModule [ "hardware" "bluetooth" "config" ] [ "hardware" "bluetooth" "settings" ])
    (lib.mkRemovedOptionModule [ "hardware" "bluetooth" "extraConfig" ] ''
      Use hardware.bluetooth.settings instead.
    '')
  ];

  options.hardware.bluetooth = {
    enable = lib.mkEnableOption "support for Bluetooth";

    hsphfpd.enable = lib.mkEnableOption "support for hsphfpd[-prototype] implementation";

    powerOnBoot = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to power up the default Bluetooth controller on boot.";
    };

    package = lib.mkPackageOption pkgs "bluez" { };

    disabledPlugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Built-in plugins to disable.";
    };

    settings = lib.mkOption {
      type = cfgFmt.type;
      default = { };
      description = ''
        System-wide bluetooth configuration written to /etc/bluetooth/main.conf.
      '';
    };

    input = lib.mkOption {
      type = cfgFmt.type;
      default = { };
      description = ''
        Configuration for the Bluetooth input service.
      '';
    };

    network = lib.mkOption {
      type = cfgFmt.type;
      default = { };
      description = ''
        Configuration for the Bluetooth network service.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.bluetooth.enable = true;
    services.bluetooth.package = cfg.package;
    services.bluetooth.disabledPlugins = cfg.disabledPlugins;
    services.bluetooth.settings = lib.recursiveUpdate defaults cfg.settings;

    environment.etc."bluetooth/input.conf".source = cfgFmt.generate "input.conf" cfg.input;
    environment.etc."bluetooth/network.conf".source = cfgFmt.generate "network.conf" cfg.network;

    environment.systemPackages = lib.optional cfg.hsphfpd.enable pkgs.hsphfpd;
    services.dbus.packages = lib.optional cfg.hsphfpd.enable pkgs.hsphfpd;
  };
}
