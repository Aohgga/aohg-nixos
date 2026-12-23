{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.upower;

  format = pkgs.formats.ini { };
in
{
  options.services.upower = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [upower](${pkgs.upower.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.upower;
      defaultText = lib.literalExpression "pkgs.upower";
      description = ''
        The package to use for `upower`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
      };
      default = { };
      description = ''
        `upower` configuration. See [upstream documentation](https://gitlab.freedesktop.org/upower/upower/-/blob/master/etc/UPower.conf)
        for additional details.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    dinit.tmpfiles.rules = [ "d /var/lib/upower 0755 root root -" ];

    services.dbus.packages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];

    dinit.services.upowerd = {
      type = "process";
      command = "${cfg.package}/libexec/upowerd";
      depends-on = [ "dbusd" ];
      waits-for = lib.optionals config.services.polkit.enable [ "polkitd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    environment.etc."UPower/UPower.conf".source = format.generate "UPower.conf" cfg.settings;
  };
}
