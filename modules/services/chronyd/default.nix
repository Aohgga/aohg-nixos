{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.chrony;
  stateDir = cfg.directory;
  chronyPkg = cfg.package;
  dispatcherScriptFile = pkgs.callPackage (
    { runCommand, srcOnly }:
    runCommand "10-chrony-onoffline" { } ''
      cp ${srcOnly chronyPkg}/examples/chrony.nm-dispatcher.onoffline $out
      substituteInPlace $out \
        --replace-fail '/usr/bin/chronyc' '${chronyPkg}/bin/chronyc'
      chmod +x $out
      patchShebangs $out
    ''
  ) { };

  configFile = pkgs.writeText "chrony.conf" ''
    ${lib.concatMapStringsSep "\n" (
      server:
      (if lib.strings.hasInfix "pool" server then "pool " else "server ")
      + server
      + " "
      + cfg.serverOption
      + lib.optionalString cfg.enableNTS " nts"
    ) cfg.servers}

    ${
      lib.optionalString
        (cfg.initstepslew.enabled && cfg.servers != [ ])
        "initstepslew ${toString cfg.initstepslew.threshold} ${lib.concatStringsSep " " cfg.servers}"
    }

    ${lib.optionalString cfg.makestep.enable "makestep ${toString cfg.makestep.threshold} ${toString cfg.makestep.limit}"}

    driftfile ${stateDir}/chrony.drift
    keyfile ${stateDir}/chrony.keys
    ${lib.optionalString cfg.enableRTCTrimming "rtcfile ${stateDir}/chrony.rtc"}
    ${lib.optionalString cfg.enableNTS "ntsdumpdir ${stateDir}"}

    ${lib.optionalString cfg.enableRTCTrimming "rtcautotrim ${toString cfg.autotrimThreshold}"}
    ${lib.optionalString (!(config.time.hardwareClockInLocalTime or false)) "rtconutc"}

    ${cfg.extraConfig}
  '';

  chronyFlags = [
    "-n"
    "-u"
    "chrony"
    "-f"
    "${configFile}"
  ]
  ++ lib.optional cfg.enableMemoryLocking "-m"
  ++ cfg.extraFlags;
in
{
  options.services.chrony = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to synchronise the clock using chrony.";
    };

    package = lib.mkPackageOption pkgs "chrony" { };

    servers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = config.networking.timeServers;
      defaultText = lib.literalExpression "config.networking.timeServers";
      description = "The set of NTP servers from which to synchronise.";
    };

    serverOption = lib.mkOption {
      type = lib.types.enum [
        "iburst"
        "offline"
      ];
      default = "iburst";
      description = "Option applied to generated server directives.";
    };

    enableMemoryLocking = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to pass -m to chronyd to lock memory.";
    };

    enableRTCTrimming = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable tracking and automatic trimming of the RTC.";
    };

    autotrimThreshold = lib.mkOption {
      type = lib.types.ints.positive;
      default = 30;
      description = "RTC autotrim threshold.";
    };

    enableNTS = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to enable Network Time Security.";
    };

    dispatcherScript = lib.mkOption {
      type = lib.types.bool;
      default = config.networking.networkmanager.enable;
      defaultText = lib.literalExpression "config.networking.networkmanager.enable";
      description = ''
        Whether to install the chrony NetworkManager dispatcher script to
        handle connectivity changes.
      '';
    };

    initstepslew = {
      enabled = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable initstepslew.";
      };
      threshold = lib.mkOption {
        type = lib.types.either lib.types.float lib.types.int;
        default = 1000;
        description = "initstepslew threshold.";
      };
    };

    makestep = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Allow chronyd to step the clock.";
      };
      threshold = lib.mkOption {
        type = lib.types.either lib.types.float lib.types.int;
        default = 0.1;
        description = "Clock error threshold for stepping.";
      };
      limit = lib.mkOption {
        type = lib.types.int;
        default = 3;
        description = "Maximum number of clock steps.";
      };
    };

    directory = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/chrony";
      description = "Directory where chrony state is stored.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Extra configuration directives appended to chrony.conf.";
    };

    extraFlags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra flags passed to chronyd.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !(
          cfg.enableRTCTrimming
          && builtins.any (line: (builtins.match "^ *rtcsync" line) != null) (
            lib.strings.splitString "\n" cfg.extraConfig
          )
        );
        message = ''
          The chrony module now configures `rtcfile` and `rtcautotrim` for you.
          These options conflict with `rtcsync` and cause chrony to crash.
          Unless you are very sure the former isn't what you want, please remove
          `rtcsync` from `services.chrony.extraConfig`.
          Alternatively, disable this behaviour by `services.chrony.enableRTCTrimming = false;`
        '';
      }
    ];

    environment.systemPackages = [ cfg.package ];

    networking.networkmanager.dispatcherScripts = lib.mkIf cfg.dispatcherScript [
      {
        type = "basic";
        source = dispatcherScriptFile;
      }
    ];

    dinit.services.chronyd = {
      type = "process";
      command = "${cfg.package}/bin/chronyd " + lib.escapeShellArgs chronyFlags;
      depends-on = [
        "local-fs"
        "tmpfiles"
      ];
      waits-for =
        [ "network.target" ]
        ++ lib.optional (config.dinit.services ? NetworkManager) "NetworkManager";
      restart = "on-failure";
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.tmpfiles.rules =
      [
        "d ${stateDir} 0750 chrony chrony - -"
        "f ${stateDir}/chrony.drift 0640 chrony chrony - -"
        "f ${stateDir}/chrony.keys 0640 chrony chrony - -"
      ]
      ++ lib.optionals cfg.enableRTCTrimming [
        "f ${stateDir}/chrony.rtc 0640 chrony chrony - -"
      ];

    users.users = {
      chrony = {
        uid = config.ids.uids.chrony;
        group = "chrony";
        description = "chrony daemon user";
        home = stateDir;
      };
    };

    users.groups = {
      chrony.gid = config.ids.gids.chrony;
    };
  };
}
