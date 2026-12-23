# S.M.A.R.T. 磁盘监控（smartd）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.smartd;
in
{
  options.services.smartd = {
    enable = lib.mkEnableOption "smartd (S.M.A.R.T. monitoring)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.smartmontools;
      defaultText = lib.literalExpression "pkgs.smartmontools";
      description = "Package providing `smartd`.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "-q"
        "never"
      ];
      description = "Additional arguments for smartd.";
    };
  };

  config = lib.mkIf cfg.enable {
    dinit.services.smartd = {
      type = "process";
      command =
        "${cfg.package}/bin/smartd -n"
        + lib.optionalString (cfg.extraArgs != [ ]) " ${lib.escapeShellArgs cfg.extraArgs}";
      depends-on = [ "local-fs" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
