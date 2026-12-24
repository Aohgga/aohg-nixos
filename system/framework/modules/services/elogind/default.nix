{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.logind;

  format = pkgs.formats.systemd { };
in
{
  options.services.logind = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to enable [elogind](${pkgs.elogind.meta.homepage}) as a system service.
      '';
    };

    settings.Login = lib.mkOption {
      inherit ((pkgs.formats.keyValue { })) type;
      default = { };
      description = ''
        `elogind` login manager configuration. See {manpage}`logind.conf(5)`
        for additional details.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    dinit.services.elogind = {
      type = "process";
      command = pkgs.writeShellScript "elogind-start" ''
        export SYSTEMD_LOG_TARGET=syslog
        exec ${pkgs.elogind}/libexec/elogind
      '';
      depends-on = [ "dbusd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    services.dbus.packages = [ pkgs.elogind ];
    services.udev.packages = [ pkgs.elogind ];

    environment.systemPackages = [ pkgs.elogind ];

    environment.etc."elogind/logind.conf.d/00-nixos.conf".source = format.generate "logind.conf" {
      inherit (cfg.settings) Login;
    };
  };
}
