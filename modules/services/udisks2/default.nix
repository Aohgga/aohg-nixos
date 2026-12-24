{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.udisks2;

  settingsFormat = pkgs.formats.ini {
    listToValue = lib.concatMapStringsSep "," (lib.generators.mkValueStringDefault { });
  };
  configFiles = lib.mapAttrs (name: value: settingsFormat.generate name value) (
    lib.mapAttrs' (name: value: lib.nameValuePair name value) cfg.settings
  );
in
{
  options.services.udisks2 = {
    enable = lib.mkEnableOption "udisks2, a DBus service that allows applications to query and manipulate storage devices";

    package = lib.mkPackageOption pkgs "udisks" { };

    mountOnMedia = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        When enabled, instructs udisks2 to mount removable drives under
        `/media/` instead of the default ACL-controlled
        `/run/media/$USER/`.
      '';
    };

    settings = lib.mkOption rec {
      type = lib.types.attrsOf settingsFormat.type;
      apply = lib.recursiveUpdate default;
      default = {
        "udisks2.conf" = {
          udisks2 = {
            modules = [ "*" ];
            modules_load_preference = "ondemand";
          };
          defaults = {
            encryption = "luks2";
          };
        };
      };
      description = ''
        Configuration written below `/etc/udisks2`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    environment.etc =
      (lib.mapAttrs' (
        name: value: lib.nameValuePair "udisks2/${name}" { source = value; }
      ) configFiles)
      // (
        let
          libblockdev = cfg.package.libblockdev;
          majorVer = lib.versions.major libblockdev.version;
        in
        {
          "libblockdev/${majorVer}/conf.d/00-default.cfg".source =
            "${libblockdev}/etc/libblockdev/${majorVer}/conf.d/00-default.cfg";
          "libblockdev/${majorVer}/conf.d/10-lvm-dbus.cfg".source =
            "${libblockdev}/etc/libblockdev/${majorVer}/conf.d/10-lvm-dbus.cfg";
        }
      );

    security.polkit.enable = true;

    services.dbus.packages = [ cfg.package ];

    dinit.tmpfiles.rules = [
      "d /var/lib/udisks2 0755 root root -"
    ]
    ++ lib.optional cfg.mountOnMedia "D! /media 0755 root root -";

    services.udev.packages = [ cfg.package ];

    services.udev.extraRules = lib.optionalString cfg.mountOnMedia ''
      ENV{ID_FS_USAGE}=="filesystem", ENV{UDISKS_FILESYSTEM_SHARED}="1"
    '';

    dinit.services.udisks2 = {
      type = "process";
      command = "${cfg.package}/libexec/udisks2/udisksd";
      depends-on = [ "dbusd" ];
      waits-for = lib.optionals config.security.polkit.enable [ "polkitd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
