{
  modules,
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.gvfs;
in
{
  imports = [ ../udisks2 ];

  options.services.gvfs = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [gvfs](https://gitlab.gnome.org/GNOME/gvfs) as a `dbus` service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.gvfs.override {
        # requires a device manager that can read udev rules
        udevSupport =
          config.services.udev.enable
          || (config.services.gardendevd or { enable = false; }).enable
          || (config.services.keventd or { enable = false; }).enable;
      };
      defaultText = lib.literalExpression "pkgs.gvfs";
      description = ''
        The package to use for `gvfs`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    programs.fuse.enable = true;
    services.udisks2.enable = true;

    services.dbus.packages = [ cfg.package ];
    services.udev.packages = [ pkgs.libmtp.out ];

    # needed for unwrapped applications
    environment.sessionVariables = {
      GIO_EXTRA_MODULES = [ "${cfg.package}/lib/gio/modules" ];
    };
  };
}
