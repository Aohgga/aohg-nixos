# Legion：mouselook 用户服务（Mech 不安装这个应用）。
{ pkgs, aohgPkgs, ... }:
{
  dinit.userServices.mouselook = {
    type = "process";
    # ydotoold 是系统服务，用户会话有时比它先起来；直接连会
    # "cannot connect /run/ydotoold/socket: Connection refused"，
    # 然后被 dinit 的重启限制停掉（turnstiled 日志里刷一堆错误）。
    command = pkgs.writeShellScript "mouselook-start" ''
      _i=0
      while [ "$_i" -lt 100 ] && [ ! -S /run/ydotoold/socket ]; do
        ${pkgs.coreutils}/bin/sleep 0.1
        _i=$((_i + 1))
      done
      # 让 ydotoold 完成 listen()，避免 socket 文件已存在但还没监听。
      ${pkgs.coreutils}/bin/sleep 0.2
      exec ${aohgPkgs.mouselook}/bin/mouselook daemon
    '';
    depends-on = [ "dbus-setenv" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };
}
