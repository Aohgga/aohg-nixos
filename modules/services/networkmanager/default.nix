{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.networking.networkmanager;

  format = pkgs.formats.ini { };

  ns = xs: pkgs.writeText "nameservers" (lib.concatStrings (map (s: "nameserver ${s}\n") xs));

  overrideNameserversScript = pkgs.writeScript "02overridedns" ''
    #!/bin/sh
    PATH=${
      with pkgs;
      lib.makeBinPath [
        gnused
        gnugrep
        coreutils
      ]
    }
    tmp=$(mktemp)
    sed '/nameserver /d' /etc/resolv.conf > $tmp
    grep 'nameserver ' /etc/resolv.conf | \
      grep -vf ${ns (cfg.appendNameservers ++ cfg.insertNameservers)} > $tmp.ns
    cat $tmp ${ns cfg.insertNameservers} $tmp.ns ${ns cfg.appendNameservers} > /etc/resolv.conf
    rm -f $tmp $tmp.ns
  '';

  ensureProfilesScript = pkgs.writeShellScript "NetworkManager-ensure-profiles" ''
    set -e
    umask 0177
    ${lib.optionalString (cfg.ensureProfiles.environmentFiles != [ ]) ''
      set -a
      ${lib.concatMapStrings (file: ". ${lib.escapeShellArg (toString file)}\n") cfg.ensureProfiles.environmentFiles}
      set +a
    ''}
    ${pkgs.coreutils}/bin/mkdir -p /run/NetworkManager/system-connections
    ${lib.concatMapStringsSep "\n" (
      profile:
      let
        file = "/run/NetworkManager/system-connections/${profile.n}.nmconnection";
      in
      "${pkgs.envsubst}/bin/envsubst -i ${format.generate (lib.escapeShellArg profile.n) profile.v} > ${lib.escapeShellArg file}"
    ) (lib.mapAttrsToList (name: value: { n = name; v = value; }) cfg.ensureProfiles.profiles)}
    ${cfg.package}/bin/nmcli connection reload
  '';

  dispatcherTypesSubdirMap = {
    basic = "";
    pre-up = "pre-up.d/";
    pre-down = "pre-down.d/";
  };

  concatPluginAttrs = attr: lib.concatMap (plugin: plugin.${attr} or [ ]) cfg.plugins;
  pluginRuntimeDeps = concatPluginAttrs "networkManagerRuntimeDeps";
  pluginDbusDeps = concatPluginAttrs "networkManagerDbusDeps";
  pluginTmpfilesRules = concatPluginAttrs "networkManagerTmpfilesRules";

  packages = [
    cfg.package
    pkgs.wpa_supplicant
  ]
  ++ cfg.plugins
  ++ pluginRuntimeDeps;

  udevApi =
    if (config.services.gardendevd or { enable = false; }).enable then
      pkgs.libudev-garden
    else if config.services.mdevd.enable || (config.services.keventd or { enable = false; }).enable then
      pkgs.libudev-zero
    else
      null;

  macAddressOptWifi = lib.mkOption {
    type = lib.types.either lib.types.str (
      lib.types.enum [
        "permanent"
        "preserve"
        "random"
        "stable"
        "stable-ssid"
      ]
    );
    default = "preserve";
    description = "Set the MAC address of the Wi-Fi interface.";
  };

  macAddressOptEth = lib.mkOption {
    type = lib.types.either lib.types.str (
      lib.types.enum [
        "permanent"
        "preserve"
        "random"
        "stable"
      ]
    );
    default = "preserve";
    description = "Set the MAC address of the Ethernet interface.";
  };
in
{
  options.networking.networkmanager = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [networkmanager](${pkgs.networkmanager.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.networkmanager.override (
        lib.optionalAttrs (udevApi != null) {
          withSystemd = false;
          udev = udevApi;
        }
      );
      defaultText = lib.literalExpression "pkgs.networkmanager";
      description = ''
        The package to use for `networkmanager`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          main.rc-manager = lib.mkOption {
            type = lib.types.enum [
              "auto"
              "file"
              "netconfig"
              "none"
              "resolvconf"
              "symlink"
              "unmanaged"
            ];
            default = "symlink";
            description = ''
              Set the `resolv.conf` management mode.
            '';
          };
        };
      };
      default = { };
      description = ''
        `networkmanager` configuration. See {manpage}`NetworkManager.conf(5)`
        for additional details.
      '';
    };

    connectionConfig = lib.mkOption {
      type = with lib.types; attrsOf (nullOr (oneOf [ bool int str ]));
      default = { };
      description = "Configuration for the [connection] section of NetworkManager.conf.";
    };

    ethernet.macAddress = macAddressOptEth;

    wifi = {
      macAddress = macAddressOptWifi;

      backend = lib.mkOption {
        type = lib.types.enum [
          "wpa_supplicant"
          "iwd"
        ];
        default = "wpa_supplicant";
        description = "Wi-Fi backend used by NetworkManager.";
      };

      powersave = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "Whether to enable Wi-Fi power saving.";
      };

      scanRandMacAddress = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to randomize the MAC address while scanning.";
      };
    };

    unmanaged = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Interfaces that NetworkManager should not manage.";
    };

    dhcp = lib.mkOption {
      type = lib.types.enum [
        "dhcpcd"
        "internal"
      ];
      default = "internal";
      description = "DHCP backend used by NetworkManager.";
    };

    logLevel = lib.mkOption {
      type = lib.types.enum [
        "OFF"
        "ERR"
        "WARN"
        "INFO"
        "DEBUG"
        "TRACE"
      ];
      default = "WARN";
      description = "Default NetworkManager logging verbosity.";
    };

    dns = lib.mkOption {
      type = lib.types.enum [
        "default"
        "dnsmasq"
        "systemd-resolved"
        "none"
      ];
      default = "default";
      description = "DNS processing mode.";
    };

    appendNameservers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Name servers appended to those from NetworkManager or DHCP.";
    };

    insertNameservers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Name servers inserted before those from NetworkManager or DHCP.";
    };

    plugins = lib.mkOption {
      type =
        let
          networkManagerPluginPackage = lib.types.package // {
            description = "NetworkManager plugin package";
            check =
              p:
              lib.assertMsg
                (lib.types.package.check p && p ? networkManagerPlugin && lib.isString p.networkManagerPlugin)
                ''
                  Package ‘${p.name}’ is not a NetworkManager plugin.
                  Those need to have a ‘networkManagerPlugin’ attribute.
                '';
          };
        in
        lib.types.listOf networkManagerPluginPackage;
      default = [ ];
      example = lib.literalExpression ''
        with pkgs; [
          networkmanager-openvpn
          networkmanager-l2tp
        ]
      '';
      description = "List of NetworkManager plugin packages to install.";
    };

    dispatcherScripts = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            source = lib.mkOption {
              type = lib.types.path;
              description = "Path to the dispatcher hook script.";
            };

            type = lib.mkOption {
              type = lib.types.enum (builtins.attrNames dispatcherTypesSubdirMap);
              default = "basic";
              description = "NetworkManager dispatcher hook type.";
            };
          };
        }
      );
      default = [ ];
      description = "NetworkManager dispatcher hook scripts.";
    };

    ensureProfiles = {
      profiles = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            freeformType = format.type;

            options = {
              connection.id = lib.mkOption {
                type = lib.types.str;
                description = "Name displayed by NetworkManager and GUIs.";
              };
              connection.type = lib.mkOption {
                type = lib.types.str;
                example = "vpn";
                description = "Connection type, such as wifi, vpn, or wireguard.";
              };
            };
          }
        );
        apply = lib.filterAttrsRecursive (name: value: value != { });
        default = { };
        description = "Declaratively define NetworkManager connection profiles.";
      };

      environmentFiles = lib.mkOption {
        type = lib.types.listOf lib.types.path;
        default = [ ];
        example = [ "/run/secrets/network-manager.env" ];
        description = "Environment files used for envsubst when generating profiles.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    networking.networkmanager.settings = lib.mkMerge [
      {
        main = {
          dhcp = lib.mkDefault cfg.dhcp;
          dns = lib.mkDefault cfg.dns;
          # nixpkgs builds NetworkManager with a hardcoded resolvconf path, so the
          # default rc-manager=auto always selects resolvconf, even when nothing
          # has set it up, silently dropping DNS updates.
          rc-manager = lib.mkIf config.programs.resolvconf.enable (lib.mkDefault "resolvconf");
        };
        logging.level = lib.mkDefault cfg.logLevel;
        connection =
          (
            lib.optionalAttrs (cfg.wifi.powersave != null) {
              "wifi.powersave" = if cfg.wifi.powersave then 3 else 2;
            }
          )
          // {
            "ethernet.cloned-mac-address" = cfg.ethernet.macAddress;
            "wifi.cloned-mac-address" = cfg.wifi.macAddress;
          }
          // cfg.connectionConfig;
        device."wifi.scan-rand-mac-address" = cfg.wifi.scanRandMacAddress;
        device."wifi.backend" = cfg.wifi.backend;
      }
      (lib.mkIf (cfg.unmanaged != [ ]) {
        keyfile.unmanaged-devices = lib.concatStringsSep ";" cfg.unmanaged;
      })
    ];

    networking.wireless.iwd.enable = lib.mkIf (cfg.wifi.backend == "iwd") true;

    boot.kernelModules = [
      "ctr"
    ];

    # NetworkManager 的 Wi-Fi 后端是 wpa_supplicant：它必须作为独立进程运行，
    # 并通过 D-Bus（fi.w1.wpa_supplicant1）暴露给 NM。NixOS 里这件事由
    # networking.wireless 模块负责；dinit 框架没有移植它，结果 NM 起来了但
    # 无线接口一直 unavailable，nmcli 扫描不到任何网络。
    # 这里按 NM 的 dbusControlled 模式起一个实例：不绑定接口（由 NM 通过
    # D-Bus 添加），-u 打开 D-Bus 接口。
    dinit.tmpfiles.rules = [
      "d /run/wpa_supplicant 0755 root root -"
    ] ++ pluginTmpfilesRules;
    dinit.services.wpa_supplicant = lib.mkIf (cfg.wifi.backend == "wpa_supplicant") {
      type = "process";
      command = "${pkgs.wpa_supplicant}/sbin/wpa_supplicant -u -Dnl80211 -c /etc/wpa_supplicant/imperative.conf -s";
      depends-on = [
        "tmpfiles"
        "dbusd"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.services.NetworkManager-ensure-profiles =
      lib.mkIf (cfg.ensureProfiles.profiles != { }) {
        type = "scripted";
        command = ensureProfilesScript;
        depends-on = [ "NetworkManager" ];
        restart = false;
        "log-type" = "buffer";
      };

    environment.systemPackages = packages;

    environment.etc =
      {
        "wpa_supplicant/imperative.conf".text = "";
        "NetworkManager/conf.d/00-nixos.conf".source =
          format.generate "00-nixos.conf" cfg.settings;

        # NM 自带的 cloud-setup dispatcher 在非 systemd 环境里调用 systemctl，
        # 每次联网都会往 dbusd 日志里刷 "systemctl: command not found"；
        # 用同名的空脚本覆盖掉。
        "NetworkManager/dispatcher.d/90-nm-cloud-setup.sh".source =
          pkgs.writeShellScript "no-nm-cloud-setup" "exit 0";
        "NetworkManager/dispatcher.d/pre-up.d/90-nm-cloud-setup.sh".source =
          pkgs.writeShellScript "no-nm-cloud-setup-pre" "exit 0";
      }
      // builtins.listToAttrs (
        map (
          pkg:
          lib.nameValuePair "NetworkManager/${pkg.networkManagerPlugin}" {
            source = "${pkg}/lib/NetworkManager/${pkg.networkManagerPlugin}";
          }
        ) cfg.plugins
      )
      // lib.listToAttrs (
        lib.imap1 (
          i: script:
          {
            name = "NetworkManager/dispatcher.d/${dispatcherTypesSubdirMap.${script.type}}03userscript${lib.fixedWidthNumber 4 i}";
            value = {
              mode = "0544";
              inherit (script) source;
            };
          }
        ) cfg.dispatcherScripts
      )
      // lib.optionalAttrs (cfg.appendNameservers != [ ] || cfg.insertNameservers != [ ]) {
        "NetworkManager/dispatcher.d/02overridedns".source = overrideNameserversScript;
      };

    services.dbus.packages = packages ++ pluginDbusDeps;
    services.udev.packages = packages;

    users.groups = {
      networkmanager.gid = config.ids.gids.networkmanager;
    };
  };
}
