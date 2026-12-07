# Legion 的 dinit + DeepSeek Harness 网页 UI，用于现场诊断。
#
# 下面的 DSH store 路径是正在运行的 NixOS 系统所使用的那个；它位于
# 同一个 /nix store（持久化在 /persistent/nix 上），因此 dinit 系统
# 可以直接执行它。如果 DSH 版本变化，请替换该路径。
{ dshPkg, ... }:
{
  imports = [ ../default.nix ];

  environment.etc."dsh/env".text = ''
    HOME=/home/aohg
    DSH_HOME=/home/aohg/.dsh
    XDG_RUNTIME_DIR=/run/user/1000
    DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
    PATH=/run/wrappers/bin:/run/current-system/sw/bin:/etc/profiles/per-user/aohg/bin
  '';

  dinit.services.dsh-web = {
    type = "process";
    command = "${dshPkg}/bin/dsh --profile nix-web --no-open --host 127.0.0.1 --port 3080";
    run-as = "aohg";
    "working-dir" = "/home/aohg";
    "env-file" = "/etc/dsh/env";
    depends-on = [ "tmpfiles" ];
    waits-for = [ "local-fs" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };
}
