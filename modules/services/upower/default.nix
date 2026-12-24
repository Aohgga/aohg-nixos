{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.upower;
in
{
  options.services.upower = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable Upower, a DBus service that provides power
        management support to applications.
      '';
    };

    package = lib.mkPackageOption pkgs "upower" { };

    enableWattsUpPro = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the Watts Up Pro device.";
    };

    noPollBatteries = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Don't poll the kernel for battery level changes.";
    };

    ignoreLid = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Ignore the lid state.";
    };

    usePercentageForPolicy = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use battery percentage for warning and action policy.";
    };

    percentageLow = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 20;
      description = "Low battery percentage threshold.";
    };

    percentageCritical = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 5;
      description = "Critical battery percentage threshold.";
    };

    percentageAction = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 2;
      description = "Percentage at which the critical power action is taken.";
    };

    timeLow = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 1200;
      description = "Low battery time threshold in seconds.";
    };

    timeCritical = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 300;
      description = "Critical battery time threshold in seconds.";
    };

    timeAction = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 120;
      description = "Time at which the critical power action is taken, in seconds.";
    };

    allowRiskyCriticalPowerAction = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Allow the risky critical power actions "Suspend" and "Ignore".
      '';
    };

    criticalPowerAction = lib.mkOption {
      type = lib.types.enum [
        "PowerOff"
        "Hibernate"
        "HybridSleep"
        "Suspend"
        "Ignore"
      ];
      default = "HybridSleep";
      description = "Action taken when a critical battery level is reached.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          let
            riskyActions = [
              "Suspend"
              "Ignore"
            ];
          in
          !(builtins.elem cfg.criticalPowerAction riskyActions)
          || cfg.allowRiskyCriticalPowerAction;
        message = ''
          services.upower.allowRiskyCriticalPowerAction must be true if
          services.upower.criticalPowerAction is set to
          '${cfg.criticalPowerAction}'.
        '';
      }
    ];

    environment.systemPackages = [ cfg.package ];
    services.dbus.packages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];
    dinit.tmpfiles.rules = [ "d /var/lib/upower 0755 root root -" ];

    environment.etc."UPower/UPower.conf".text = lib.generators.toINI { } {
      UPower = {
        EnableWattsUpPro = cfg.enableWattsUpPro;
        NoPollBatteries = cfg.noPollBatteries;
        IgnoreLid = cfg.ignoreLid;
        UsePercentageForPolicy = cfg.usePercentageForPolicy;
        PercentageLow = cfg.percentageLow;
        PercentageCritical = cfg.percentageCritical;
        PercentageAction = cfg.percentageAction;
        TimeLow = cfg.timeLow;
        TimeCritical = cfg.timeCritical;
        TimeAction = cfg.timeAction;
        AllowRiskyCriticalPowerAction = cfg.allowRiskyCriticalPowerAction;
        CriticalPowerAction = cfg.criticalPowerAction;
      };
    };

    dinit.services.upowerd = {
      type = "process";
      command = "${cfg.package}/libexec/upowerd";
      depends-on = [ "dbusd" ];
      waits-for = lib.optionals config.security.polkit.enable [ "polkitd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
