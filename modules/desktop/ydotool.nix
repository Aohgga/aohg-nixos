# ydotool 的 dinit 后端（ydotoold）。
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

    group = lib.mkOption {
      type = lib.types.str;
      default = "ydotool";
      description = "Group for ydotool clients.";
    };

    socketPath = lib.mkOption {
      type = lib.types.str;
      default = "/run/ydotoold/socket";
      description = "Daemon socket path; also exported as YDOTOOL_SOCKET.";
    };

    dinit-health.enable = lib.mkEnableOption "dinit health check for ydotool";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    hardware.uinput.enable = true;
    hardware.uinput.group = lib.mkDefault "input";
    aohg.user.extraGroups = [ cfg.group ];
    users.groups.${cfg.group} = { };
    dinit.tmpfiles.rules = [
      "d /run/ydotoold 0755 ${cfg.user} ${cfg.group} -"
    ];

    environment.variables.YDOTOOL_SOCKET = cfg.socketPath;
    security.pam.environment.YDOTOOL_SOCKET.default = cfg.socketPath;

    services.dinit-health.services = lib.mkIf cfg.dinit-health.enable [ "ydotoold" ];

    dinit.services.ydotoold = {
      type = "process";
      command = pkgs.writeShellScript "ydotoold-start" ''
        _i=0
        while [ "$_i" -lt 600 ] && [ ! -w /dev/uinput ]; do
          ${pkgs.coreutils}/bin/sleep 0.2
          _i=$((_i + 1))
        done
        exec ${cfg.package}/bin/ydotoold --socket-path=${cfg.socketPath} --socket-perm=0600
      '';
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
