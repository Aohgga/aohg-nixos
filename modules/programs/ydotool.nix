# 官方 programs.ydotool 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.ydotool;
  runtimeDirectory = "ydotoold";
in
{
  options.programs.ydotool = {
    enable = lib.mkEnableOption ''
      ydotoold system service and {command}`ydotool` for members of
      {option}`programs.ydotool.group`
    '';

    group = lib.mkOption {
      type = lib.types.str;
      default = "ydotool";
      description = ''
        Group which users must be in to use {command}`ydotool`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups."${cfg.group}" = { };

    environment.systemPackages = [ pkgs.ydotool ];

    environment.variables.YDOTOOL_SOCKET = "/run/${runtimeDirectory}/socket";

    dinit.tmpfiles.rules = [
      "d /run/${runtimeDirectory} 0750 root ${cfg.group} -"
    ];

    dinit.services.ydotoold = {
      type = "process";
      command = pkgs.writeShellScript "ydotoold-start" ''
        exec ${pkgs.util-linux}/bin/setpriv \
          --reuid=0 \
          --regid="$(${pkgs.coreutils}/bin/id -g ${lib.escapeShellArg cfg.group})" \
          --clear-groups \
          ${lib.getExe' pkgs.ydotool "ydotoold"} \
          --socket-path=${lib.escapeShellArg config.environment.variables.YDOTOOL_SOCKET} \
          --socket-perm=0660
      '';
      depends-on = [ "tmpfiles" ];
      waits-for = [
        "udev-settle"
        "local-fs"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      options = "no-new-privs";
    };
  };
}
