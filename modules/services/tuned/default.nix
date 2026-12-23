# TuneD for dinit: generates the same basic config files as the NixOS module
# and runs tuned/tuned-ppd as dinit services.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.tuned;
  bool = b: if b then "true" else "false";
in
{
  options.services.tuned = {
    enable = lib.mkEnableOption "TuneD";

    package = lib.mkPackageOption pkgs "tuned" { };

    ppdSupport = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run tuned-ppd and configure its profile mapping.";
    };

    ppdSettings = lib.mkOption {
      type = lib.types.submodule {
        options = {
          main = lib.mkOption {
            type = lib.types.submodule {
              options = {
                default = lib.mkOption {
                  type = lib.types.str;
                  default = "balanced";
                };
                battery_detection = lib.mkOption {
                  type = lib.types.bool;
                  default = true;
                };
              };
            };
            default = { };
          };
          profiles = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {
              power-saver = "powersave";
              balanced = "balanced";
              performance = "throughput-performance";
            };
          };
          battery = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {
              balanced = "balanced-battery";
            };
          };
        };
      };
      default = { };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    services.dbus.packages = [ cfg.package ];

    environment.etc = {
      "tuned/tuned-main.conf".text = ''
        daemon=true
        default_instance_priority=0
        dynamic_tuning=false
        profile_dirs=${cfg.package}/lib/tuned/profiles,/etc/tuned/profiles
        reapply_sysctl=true
        recommend_command=true
        sleep_interval=1
        update_interval=10
      '';
    }
    // lib.optionalAttrs cfg.ppdSupport {
      "tuned/ppd.conf".text = ''
        [battery]
        balanced=${builtins.getAttr "balanced" cfg.ppdSettings.battery}

        [main]
        battery_detection=${bool cfg.ppdSettings.main.battery_detection}
        default=${cfg.ppdSettings.main.default}

        [profiles]
        balanced=${builtins.getAttr "balanced" cfg.ppdSettings.profiles}
        performance=${builtins.getAttr "performance" cfg.ppdSettings.profiles}
        power-saver=${builtins.getAttr "power-saver" cfg.ppdSettings.profiles}
      '';
    };

    services.power-profiles-daemon.enable = lib.mkForce false;

    dinit.services.tuned = {
      type = "process";
      command = pkgs.writeShellScript "tuned-start" ''
        mkdir -p /run/tuned
        exec ${cfg.package}/bin/tuned -l -P
      '';
      depends-on = [ "dbusd" ];
      waits-for = [
        "polkitd"
        "upowerd"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.services.tuned-ppd = lib.mkIf cfg.ppdSupport {
      type = "process";
      command = pkgs.writeShellScript "tuned-ppd-start" ''
        # depends-on 只保证 tuned 进程启动，不保证它已持有 D-Bus 名称。
        for _ in $(${pkgs.coreutils}/bin/seq 1 100); do
          if ${pkgs.dbus}/bin/dbus-send --system --print-reply \
            --dest=org.freedesktop.DBus /org/freedesktop/DBus \
            org.freedesktop.DBus.NameHasOwner string:com.redhat.tuned 2>/dev/null \
            | ${pkgs.gnugrep}/bin/grep -q 'boolean true'; then
            break
          fi
          ${pkgs.coreutils}/bin/sleep 0.2
        done
        exec ${cfg.package}/bin/tuned-ppd -l
      '';
      depends-on = [ "tuned" ];
      waits-for = [ "upowerd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
