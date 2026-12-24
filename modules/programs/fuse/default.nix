{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.fuse;
in
{
  options.programs.fuse = {
    enable = lib.mkEnableOption "fuse";

    mountMax = lib.mkOption {
      type = lib.types.ints.between 0 32767;
      default = 1000;
      description = ''
        Set the maximum number of FUSE mounts allowed to non-root users.
      '';
    };

    userAllowOther = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Allow non-root users to specify the `allow_other` or `allow_root`
        mount options.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.fuse3 ];

    security.wrappers.fusermount3 = {
      group = "root";
      owner = "root";
      setuid = true;
      source = "${lib.getBin pkgs.fuse3}/bin/fusermount3";
    };

    environment.etc."fuse.conf".text = ''
      ${lib.optionalString (!cfg.userAllowOther) "#"}user_allow_other
      mount_max = ${toString cfg.mountMax}
    '';
  };
}
