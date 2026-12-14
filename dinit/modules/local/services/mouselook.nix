# mouselook 守护进程（鼠标视角工具的用户服务）。
{ config, lib, pkgs, aohgPkgs, ... }:
let
  cfg = config.aohg.services.mouselook;
in
{
  options.aohg.services.mouselook = {
    enable = lib.mkEnableOption "mouselook 用户服务";

    package = lib.mkOption {
      type = lib.types.package;
      default = aohgPkgs.mouselook;
      description = "mouselook 包。";
    };
  };

  config = lib.mkIf cfg.enable {
    dinit.userServices.mouselook = {
      type = "process";
      command = pkgs.writeShellScript "mouselook-start" ''
        _i=0
        while [ "$_i" -lt 100 ] && [ ! -S /run/ydotoold/socket ]; do
          ${pkgs.coreutils}/bin/sleep 0.1
          _i=$((_i + 1))
        done
        # 让 ydotoold 完成 listen()，避免 socket 文件已存在但还没监听。
        ${pkgs.coreutils}/bin/sleep 0.2
        exec ${cfg.package}/bin/mouselook daemon
      '';
      depends-on = [ "dbus-setenv" ];
      restart = true;
    };
  };
}
