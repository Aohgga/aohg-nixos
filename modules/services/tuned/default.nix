{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.tuned;

  ppdSettingsFormat = pkgs.formats.ini { };
  profileFormat = pkgs.formats.ini { };
  recommendFormat = pkgs.formats.ini { };
  settingsFormat = pkgs.formats.iniWithGlobalSection { };
  persistRoot = config.aohg.persistence.system.root;

  ppdSettingsSubmodule = {
    freeformType = ppdSettingsFormat.type;

    options = {
      main = lib.mkOption {
        type = lib.types.submodule {
          options = {
            default = lib.mkOption {
              type = lib.types.str;
              default = "balanced";
              description = "Default PPD profile.";
              example = "performance";
            };

            battery_detection = lib.mkEnableOption "battery detection" // {
              default = true;
            };
          };
        };
        default = { };
        description = "Core configuration for power-profiles-daemon support.";
      };

      profiles = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {
          power-saver = "powersave";
          balanced = "balanced";
          performance = "throughput-performance";
        };
        description = "Map of PPD profiles to native TuneD profiles.";
      };

      battery = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {
          balanced = "balanced-battery";
        };
        description = "Map of PPD battery states to TuneD profiles.";
      };
    };
  };

  settingsSubmodule = {
    freeformType = settingsFormat.type;

    options = {
      daemon = lib.mkEnableOption "the use of a daemon for TuneD" // {
        default = true;
      };

      dynamic_tuning = lib.mkEnableOption "dynamic tuning";

      sleep_interval = lib.mkOption {
        type = lib.types.int;
        default = 1;
        description = "Interval in which the TuneD daemon checks for events (in seconds).";
      };

      update_interval = lib.mkOption {
        type = lib.types.int;
        default = 10;
        description = "Update interval for dynamic tuning (in seconds).";
      };

      recommend_command = lib.mkEnableOption "recommend functionality" // {
        default = true;
      };

      reapply_sysctl =
        lib.mkEnableOption "the reapplying of global sysctls after TuneD sysctls are applied"
        // {
          default = true;
        };

      default_instance_priority = lib.mkOption {
        type = lib.types.int;
        default = 0;
        description = "Default instance (unit) priority.";
      };

      profile_dirs = lib.mkOption {
        type = lib.types.str;
        default = "/etc/tuned/profiles";
        apply = dirs: "${cfg.package}/lib/tuned/profiles," + dirs;
        description = "Directories to search for profiles, separated by `,` or `;`.";
      };
    };
  };
in
{
  options.services.tuned = {
    enable = lib.mkEnableOption "TuneD";

    package = lib.mkPackageOption pkgs "tuned" { };

    ppdSettings = lib.mkOption {
      type = lib.types.submodule ppdSettingsSubmodule;
      default = { };
      description = ''
        Settings for TuneD's power-profiles-daemon compatibility service.
      '';
    };

    ppdSupport = lib.mkEnableOption "translation of power-profiles-daemon API calls to TuneD" // {
      default = true;
    };

    persistState = lib.mkEnableOption "persist TuneD active profile and PPD state files" // {
      default = false;
    };

    profiles = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          freeformType = profileFormat.type;
        }
      );
      default = { };
      description = ''
        Profiles for TuneD, written under `/etc/tuned/profiles/<name>/tuned.conf`.
      '';
    };

    recommend = lib.mkOption {
      type = recommendFormat.type;
      default = { };
      description = ''
        TuneD rules for `recommend_profile`, written to `/etc/tuned/recommend.conf`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule settingsSubmodule;
      default = { };
      description = ''
        Configuration for TuneD, written to `/etc/tuned/tuned-main.conf`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.security.polkit.enable;
        message = "`services.tuned` requires `security.polkit` to be enabled.";
      }

      {
        assertion = cfg.settings.dynamic_tuning -> cfg.settings.daemon;
        message = "`services.tuned.settings.dynamic_tuning` requires `services.tuned.settings.daemon = true`.";
      }

      {
        assertion = cfg.ppdSupport -> config.services.upower.enable;
        message = "`services.tuned.ppdSupport` requires `services.upower` to be enabled.";
      }
    ]
    ++ lib.optionals (builtins.hasAttr "power-profiles-daemon" config.services) [
      {
        assertion = !config.services.power-profiles-daemon.enable;
        message = "`services.tuned` conflicts with `services.power-profiles-daemon`.";
      }
    ];

    environment = {
      etc = lib.mkMerge [
        {
          "tuned/tuned-main.conf".source = settingsFormat.generate "tuned-main.conf" {
            sections = { };
            globalSection = cfg.settings;
          };
        }
        (lib.mkIf cfg.ppdSupport {
          "tuned/ppd.conf".source = ppdSettingsFormat.generate "ppd.conf" cfg.ppdSettings;
        })
        (lib.mkIf (cfg.settings.recommend_command && cfg.recommend != { }) {
          "tuned/recommend.conf".source = recommendFormat.generate "recommend.conf" cfg.recommend;
        })
        (lib.mapAttrs' (
          name: value:
          lib.nameValuePair "tuned/profiles/${name}/tuned.conf" {
            source = profileFormat.generate "tuned.conf" value;
          }
        ) cfg.profiles)
      ];
      systemPackages = [ cfg.package ];
    };

    security.polkit = {
      enable = lib.mkDefault true;
      enablePkexecWrapper = lib.mkDefault true;
    };

    services = {
      dbus.packages = [ cfg.package ];
      power-profiles-daemon.enable = lib.mkForce false;
      upower.enable = lib.mkIf cfg.ppdSupport true;
    };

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

    dinit.tmpfiles.rules = lib.optionals cfg.persistState [
      # /etc/tuned 由 NixOS 生成配置，不能整目录持久化；只把运行状态文件
      # 链接到持久化目录，避免盖住 ppd.conf / tuned-main.conf。
      "d ${persistRoot}/etc/tuned 0755 root root -"
      "f ${persistRoot}/etc/tuned/active_profile 0644 root root -"
      "f ${persistRoot}/etc/tuned/ppd_base_profile 0644 root root -"
      "f ${persistRoot}/etc/tuned/profile_mode 0644 root root -"
      "f ${persistRoot}/etc/tuned/post_loaded_profile 0644 root root -"
      "L+ /etc/tuned/active_profile - - - - ${persistRoot}/etc/tuned/active_profile"
      "L+ /etc/tuned/ppd_base_profile - - - - ${persistRoot}/etc/tuned/ppd_base_profile"
      "L+ /etc/tuned/profile_mode - - - - ${persistRoot}/etc/tuned/profile_mode"
      "L+ /etc/tuned/post_loaded_profile - - - - ${persistRoot}/etc/tuned/post_loaded_profile"
    ];
  };
}
