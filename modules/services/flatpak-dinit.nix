{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.flatpak;
in
{
  options.services.flatpak = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [flatpak](${pkgs.flatpak.meta.homepage}).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.flatpak.override { withSystemd = false; };
      defaultText = lib.literalExpression "pkgs.flatpak.override { withSystemd = false; }";
      description = ''
        The package to use for `flatpak`.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.xdg.portal.enable;
        message = "To use Flatpak you must enable XDG Desktop Portals with xdg.portal.enable.";
      }
    ];

    environment.systemPackages = [
      cfg.package
      # document portal 的文件授权依赖 FUSE 及其 setuid 挂载工具。
      pkgs.fuse3
    ];

    boot.kernelModules = [ "fuse" ];
    programs.fuse.enable = true;

    services.dbus.packages = [ cfg.package ];
    systemd.tmpfiles.packages = [ cfg.package ];

    security.polkit.enable = true;
    fonts.fontDir.enable = true;

    security.pam.environment = {
      PATH.default = lib.mkBefore [
        "@{HOME}/.local/share/flatpak/exports/bin"
        "/var/lib/flatpak/exports/bin"
      ];
      XDG_DATA_DIRS.default = [
        "@{HOME}/.local/share/flatpak/exports/share"
        "/var/lib/flatpak/exports/share"
      ];
    };

    users.users.flatpak = {
      description = "Flatpak system helper";
      group = "flatpak";
      isSystemUser = true;
    };

    users.groups.flatpak = { };
  };
}
