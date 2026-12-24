{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.services.pipewire;

  udevApi =
    if (config.services.gardendevd or { enable = false; }).enable then
      pkgs.libudev-garden
    else if config.services.mdevd.enable || (config.services.keventd or { enable = false; }).enable then
      pkgs.libudev-zero
    else
      null;

  format = pkgs.formats.json { };

  extraConfigPkg = pkgs.linkFarm "pipewire-extra-config" (
    lib.concatMapAttrs (
      location: config:
      lib.mapAttrs' (
        name: value:
        lib.nameValuePair "share/pipewire/${location}.conf.d/${name}.conf" (format.generate name value)
      ) config
    ) cfg.extraConfig
  );

  configs = pkgs.buildEnv {
    name = "pipewire-configs";
    paths =
      cfg.configPackages
      ++ [ extraConfigPkg ]
      ++ lib.optionals cfg.wireplumber.enable cfg.wireplumber.configPackages;
    pathsToLink = [ "/share/pipewire" ];
  };

  requiredLv2Packages = lib.flatten (
    map (p: p.passthru.requiredLv2Packages or [ ]) cfg.configPackages
  );

  lv2Plugins = pkgs.buildEnv {
    name = "pipewire-lv2-plugins";
    paths = cfg.extraLv2Packages ++ requiredLv2Packages;
    pathsToLink = [ "/lib/lv2" ];
  };

  requiredLadspaPackages = lib.flatten (
    map (p: p.passthru.requiredLadspaPackages or [ ]) cfg.configPackages
  );

  ladspaPlugins = pkgs.buildEnv {
    name = "pipewire-ladspa-plugins";
    paths = cfg.extraLadspaPackages ++ requiredLadspaPackages;
    pathsToLink = [ "/lib/ladspa" ];
  };

  pluginsEnv = {
    LV2_PATH = "${lv2Plugins}/lib/lv2";
    LADSPA_PATH = "${ladspaPlugins}/lib/ladspa";
  };

  enable32BitAlsaPlugins =
    cfg.alsa.support32Bit && pkgs.stdenv.hostPlatform.isx86_64 && pkgs.pkgsi686Linux.pipewire != null;

  pipewire' =
    (pkgs.pipewire.override (
      lib.optionalAttrs
        (
          config.services.mdevd.enable
          || (config.services.keventd or { enable = false; }).enable
          || (config.services.gardendevd or { enable = false; }).enable
        )
        {
          enableSystemd = false;
          udev = udevApi;
        }
    )).overrideAttrs
      (o: {
        # https://gitlab.freedesktop.org/pipewire/pipewire/-/issues/2398#note_2967898
        patches =
          o.patches or [ ]
          ++
            lib.optionals
              (config.services.mdevd.enable || (config.services.keventd or { enable = false; }).enable)
              [
                ./pipewire.patch
              ];
      });

  pipewire32' =
    (pkgs.pkgsi686Linux.pipewire.override (
      lib.optionalAttrs
        (
          config.services.mdevd.enable
          || (config.services.keventd or { enable = false; }).enable
          || (config.services.gardendevd or { enable = false; }).enable
        )
        {
          enableSystemd = false;
          udev = udevApi;
        }
    )).overrideAttrs
      (o: {
        patches =
          o.patches or [ ]
          ++
            lib.optionals
              (config.services.mdevd.enable || (config.services.keventd or { enable = false; }).enable)
              [
                ./pipewire.patch
              ];
      });

  # The package doesn't output to $out/lib/pipewire directly so that the
  # overlays can use the outputs to replace the originals in FHS environments.
  #
  # This doesn't work in general because of missing development information.
  jack-libs = pkgs.runCommand "jack-libs" { } ''
    mkdir -p "$out/lib"
    ln -s "${cfg.package.jack}/lib" "$out/lib/pipewire"
  '';
in
{
  options.services.pipewire = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [pipewire](${pkgs.pipewire.meta.homepage}).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pipewire';
      defaultText = lib.literalExpression "pkgs.pipewire";
      description = ''
        The package to use for `pipewire`.
      '';
    };

    socketActivation = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Automatically run PipeWire when connections are made to the PipeWire socket.";
    };

    audio = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.alsa.enable || cfg.jack.enable || cfg.pulse.enable;
        defaultText = lib.literalExpression "cfg.alsa.enable || cfg.jack.enable || cfg.pulse.enable";
        description = "Whether to use PipeWire as the primary sound server.";
      };
    };

    alsa = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to enable `ALSA` support.
        '';
      };

      support32Bit = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to enable 32-bit `ALSA` support on 64-bit systems.
        '';
      };
    };

    jack = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to enable `JACK` support.
        '';
      };
    };

    raopOpenFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Opens UDP/6001-6002 for RAOP/Airplay.";
    };

    pulse = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable PulseAudio server emulation.";
      };
    };

    systemWide = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use a system-wide PipeWire service instead of per-user services.";
    };

    extraConfig = {
      pipewire = lib.mkOption {
        type = lib.types.attrsOf format.type;
        default = { };
        description = "Drop-in files for pipewire.conf.";
      };

      client = lib.mkOption {
        type = lib.types.attrsOf format.type;
        default = { };
        description = "Drop-in files for client.conf.";
      };

      jack = lib.mkOption {
        type = lib.types.attrsOf format.type;
        default = { };
        description = "Drop-in files for jack.conf.";
      };

      pipewire-pulse = lib.mkOption {
        type = lib.types.attrsOf format.type;
        default = { };
        description = "Drop-in files for pipewire-pulse.conf.";
      };
    };

    configPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Packages that provide share/pipewire configuration.";
    };

    extraLv2Packages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra LV2 plugin packages for PipeWire.";
    };

    extraLadspaPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra LADSPA plugin packages for PipeWire.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package
    ]
    ++ lib.optionals cfg.jack.enable [ jack-libs ];

    services.udev.packages = [ cfg.package ];
    services.mdevd.hotplugRules = ''
      snd/.*  root:audio 0660
    '';

    environment.etc = {
      "security/limits.conf".text = ''
        @audio   -   rtprio     95
        @audio   -   nice       -19
        @audio   -   memlock    4194304
        # systemd 的 DefaultLimitMEMLOCK 是 64M；dinit 没有默认，补上。
        *        -   memlock    67108864
      '';

      "pipewire".source = "${configs}/share/pipewire";
      "dinit/pipewire.env".text = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (key: value: "${key}=${value}") pluginsEnv
      ) + "\n";
    }
    // lib.optionalAttrs cfg.alsa.enable {
      "alsa/conf.d/49-pipewire-modules.conf" = {
        text = ''
          pcm_type.pipewire {
            libs.native = ${cfg.package}/lib/alsa-lib/libasound_module_pcm_pipewire.so ;
            ${lib.optionalString enable32BitAlsaPlugins "libs.32Bit = ${pipewire32'}/lib/alsa-lib/libasound_module_pcm_pipewire.so ;"}
          }
          ctl_type.pipewire {
            libs.native = ${cfg.package}/lib/alsa-lib/libasound_module_ctl_pipewire.so ;
            ${lib.optionalString enable32BitAlsaPlugins "libs.32Bit = ${pipewire32'}/lib/alsa-lib/libasound_module_ctl_pipewire.so ;"}
          }
        '';
      };

      "alsa/conf.d/50-pipewire.conf".source = "${cfg.package}/share/alsa/alsa.conf.d/50-pipewire.conf";
      "alsa/conf.d/99-pipewire-default.conf".source =
        "${cfg.package}/share/alsa/alsa.conf.d/99-pipewire-default.conf";
    };

    security.pam.environment = {
      LD_LIBRARY_PATH.default = lib.mkIf cfg.jack.enable [ "${cfg.package.jack}/lib" ];
    };

    networking.firewall.allowedUDPPorts = lib.mkIf cfg.raopOpenFirewall [
      6001
      6002
    ];

    dinit.userServices.pipewire = lib.mkIf (!cfg.systemWide) {
      type = "process";
      command = "${cfg.package}/bin/pipewire";
      depends-on = [ "dbus-setenv" ];
      "env-file" = "/etc/dinit/pipewire.env";
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      boot = false;
    };

    dinit.userServices.pipewire-pulse = lib.mkIf (cfg.pulse.enable && !cfg.systemWide) {
      type = "process";
      command = "${cfg.package}/bin/pipewire-pulse";
      depends-on = [ "pipewire" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      boot = false;
    };

    dinit.services.pipewire = lib.mkIf cfg.systemWide {
      type = "process";
      command = "${cfg.package}/bin/pipewire";
      "run-as" = "pipewire";
      depends-on = [ "dbusd" ];
      "env-file" = "/etc/dinit/pipewire.env";
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.services.pipewire-pulse = lib.mkIf (cfg.systemWide && cfg.pulse.enable) {
      type = "process";
      command = "${cfg.package}/bin/pipewire-pulse";
      "run-as" = "pipewire";
      depends-on = [ "pipewire" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    users.users.pipewire = lib.mkIf cfg.systemWide {
      uid = config.ids.uids.pipewire;
      group = "pipewire";
      extraGroups = [
        "audio"
        "video"
      ]
      ++ lib.optional config.security.rtkit.enable "rtkit";
      description = "PipeWire system service user";
      isSystemUser = true;
      home = "/var/lib/pipewire";
      createHome = true;
    };

    users.groups.pipewire.gid = lib.mkIf cfg.systemWide config.ids.gids.pipewire;
  };
}
