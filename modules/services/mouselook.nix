# mouselook 通用用户服务：共享配置只写 aohg.services.mouselook，由 dinit 启动。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.services.mouselook;
  start = pkgs.writeShellScript "mouselook-start" ''
    ${lib.optionalString (cfg.user != null) ''
      if [ "$(${pkgs.coreutils}/bin/id -un)" != ${lib.escapeShellArg cfg.user} ]; then
        exec ${pkgs.coreutils}/bin/sleep 2147483647
      fi
    ''}
    _i=0
    while [ "$_i" -lt 100 ] && [ ! -S /run/ydotoold/socket ]; do
      ${pkgs.coreutils}/bin/sleep 0.1
      _i=$((_i + 1))
    done
    # 让 ydotoold 完成 listen()，避免 socket 文件已存在但还没监听。
    ${pkgs.coreutils}/bin/sleep 0.2
    exec ${cfg.package}/bin/mouselook daemon
  '';
in
{
  options.aohg.services.mouselook = {
    enable = lib.mkEnableOption "mouselook 用户服务";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.mouselook;
      description = "mouselook 包。";
    };
    user = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "只在该用户的 dinit 实例中启动；null 表示所有用户。";
    };
    dinit-health.enable = lib.mkEnableOption "dinit health check for mouselook";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      environment.systemPackages = [ cfg.package ];
    })
    (lib.mkIf cfg.enable {
      services.dinit-health.userServices = lib.mkIf cfg.dinit-health.enable [ "mouselook" ];

      dinit.userServices.mouselook = {
        type = "process";
        command = start;
        depends-on = [ "dbus-setenv" ];
        restart = true;
        "restart-delay" = 1;
      };
    })
  ];
}
