{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.power-profiles-daemon;
in
{
  options.services.power-profiles-daemon = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [power-profiles-daemon](${pkgs.power-profiles-daemon.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkPackageOption pkgs "power-profiles-daemon" { };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !(config.services ? tlp && config.services.tlp.enable);
        message = ''
          services.power-profiles-daemon conflicts with services.tlp.
        '';
      }
      {
        assertion = !(config.services ? auto-cpufreq && config.services.auto-cpufreq.enable);
        message = ''
          services.power-profiles-daemon conflicts with services.auto-cpufreq.
        '';
      }
    ];

    environment.systemPackages = [ cfg.package ];
    dinit.tmpfiles.rules = [ "d /var/lib/power-profiles-daemon 0755 root root -" ];

    services.dbus.packages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];

    dinit.services.power-profiles-daemon = {
      type = "process";
      command = "${cfg.package}/libexec/power-profiles-daemon";
      depends-on = [ "dbusd" ];
      waits-for = lib.optionals config.security.polkit.enable [ "polkitd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
