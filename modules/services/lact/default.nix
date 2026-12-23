# lact (Linux AMDGPU Control Tool) daemon.
#
# Upstream ships a systemd unit; this module runs the same daemon as a dinit
# service so hosts can just enable `services.lact.enable`.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.lact;
in
{
  options.services.lact = {
    enable = lib.mkEnableOption "the lact daemon (lactd)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.lact;
      defaultText = lib.literalExpression "pkgs.lact";
      description = "The lact package to use.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    dinit.services.lactd = {
      type = "process";
      command = "${cfg.package}/bin/lact daemon";
      depends-on = [
        "local-fs"
        "udev-settle"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.tmpfiles.rules = [
      "d /etc/lact 0755 root root -"
      "d /var/lib/lact 0755 root root -"
    ];
  };
}
