# 官方 xdg.portal 模块的 dinit 版；服务本身由 D-Bus 激活。
{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  associationOptions =
    with types;
    attrsOf (coercedTo (either (listOf str) str) (x: lib.concatStringsSep ";" (lib.toList x)) str);

  cfg = config.xdg.portal;
  packages = [
    pkgs.xdg-desktop-portal
    pkgs.xdg-utils
  ]
  ++ cfg.extraPortals;
in
{
  options.xdg.portal = {
    enable =
      mkEnableOption "[xdg desktop integration](https://github.com/flatpak/xdg-desktop-portal)"
      // {
        default = false;
      };

    extraPortals = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = ''
        List of additional portals to add to the path.
      '';
    };

    xdgOpenUsePortal = mkOption {
      type = types.bool;
      default = false;
      description = "Whether xdg-open should use the portal.";
    };

    config = mkOption {
      type = types.attrsOf associationOptions;
      default = { };
      description = ''
        Per-desktop portal backend preferences; "common" becomes portals.conf.
      '';
    };

    configPackages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Packages providing XDG portal configuration.";
    };
  };

  config = mkIf cfg.enable {
    warnings = lib.optional (cfg.configPackages == [ ] && cfg.config == { }) ''
      xdg-desktop-portal 1.17 requires xdg.portal.config or xdg.portal.configPackages
      to select portal backends.
    '';

    assertions = [
      {
        assertion = cfg.extraPortals != [ ];
        message = "Setting xdg.portal.enable to true requires a portal implementation in xdg.portal.extraPortals.";
      }
    ];

    services.dbus.packages = packages;

    environment = {
      systemPackages = packages ++ cfg.configPackages;

      pathsToLink = [
        "/share/xdg-desktop-portal"
        "/share/applications"
      ];

      sessionVariables = {
        NIXOS_XDG_OPEN_USE_PORTAL = lib.mkIf cfg.xdgOpenUsePortal "1";
      };

      etc = lib.concatMapAttrs (
        desktop: conf:
        lib.optionalAttrs (conf != { }) {
          "xdg/xdg-desktop-portal/${
            lib.optionalString (desktop != "common") "${desktop}-"
          }portals.conf".text = lib.generators.toINI { } { preferred = conf; };
        }
      ) cfg.config;
    };
  };
}
