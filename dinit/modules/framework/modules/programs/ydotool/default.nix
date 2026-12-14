# ydotool 后端（ydotoold）。
#
# 需要 uinput（/dev/uinput）；dinit 的 tmpfiles 不建 /dev 节点，所以启用
# 模块让 devtmpfs 生成设备，并用 udev 规则给 input 组权限。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.ydotool;

  user = config.users.users.${cfg.user};
  home = user.home;
in
{
  options.programs.ydotool = {
    enable = lib.mkEnableOption "ydotool daemon";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.ydotool;
      defaultText = lib.literalExpression "pkgs.ydotool";
      description = "Package providing `ydotool`/`ydotoold`.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "aohg";
      description = "User the daemon runs as (needs access to /dev/uinput).";
    };

    socketPath = lib.mkOption {
      type = lib.types.str;
      default = "/run/ydotoold/socket";
      description = "Daemon socket path; also exported as YDOTOOL_SOCKET.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.uinput.enable = true;

    environment.systemPackages = [ cfg.package ];

    environment.variables.YDOTOOL_SOCKET = cfg.socketPath;
    security.pam.environment.YDOTOOL_SOCKET.default = cfg.socketPath;

    dinit.services.ydotoold = {
      type = "process";
      command = "${cfg.package}/bin/ydotoold --socket-path=${cfg.socketPath} --socket-perm=0600";
      run-as = cfg.user;
      options = "no-new-privs";
      "working-dir" = home;
      depends-on = [ "tmpfiles" ];
      waits-for = [
        "udev-settle"
        "local-fs"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
