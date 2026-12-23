# sched_ext 调度器加载器（scx_loader）。
#
# scx_loader 是 D-Bus 服务：连不上 /run/dbus/system_bus_socket 时会永久
# 退化成 monitor 模式，default_sched 永远不会被加载。启动脚本会先等
# socket 出现；另加一个一次性 scx-sched 任务用 scxctl restore 兜底。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.scx-loader;
in
{
  options.services.scx-loader = {
    enable = lib.mkEnableOption "scx_loader (sched_ext scheduler loader)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.scx-loader;
      defaultText = lib.literalExpression "pkgs.scx-loader";
      description = "Package providing `scx_loader` and `scxctl`.";
    };

    defaultSched = lib.mkOption {
      type = lib.types.str;
      default = "scx_bpfland";
      example = "scx_lavd";
      description = "Scheduler written to /etc/scx_loader.toml as default_sched.";
    };

    scxctl = lib.mkOption {
      type = lib.types.package;
      default = pkgs.scx-loader;
      defaultText = lib.literalExpression "pkgs.scx-loader";
      description = "Package providing `scxctl` for the fallback restore task.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package
      cfg.scxctl
      pkgs.scx.rustscheds
    ];

    environment.etc."scx_loader.toml".text = ''
      default_sched = "${cfg.defaultSched}"
    '';

    dinit.services.scx-loader = {
      type = "process";
      command = pkgs.writeShellScript "scx-loader-start" ''
        _i=0
        while [ "$_i" -lt 100 ]; do
          [ -S /run/dbus/system_bus_socket ] &&
            ${pkgs.dbus}/bin/busctl --system list >/dev/null 2>&1 && break
          ${pkgs.coreutils}/bin/sleep 0.1
          _i=$((_i + 1))
        done
        exec ${cfg.package}/bin/scx_loader -a
      '';
      depends-on = [ "dbusd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.services.scx-sched = {
      type = "scripted";
      command = pkgs.writeShellScript "scx-sched-start" ''
        # 最多等 5 秒（boot.d 里 dinit 会 waits-for 它，不能拖太久）。
        _i=0
        while [ "$_i" -lt 25 ]; do
          if ${cfg.scxctl}/bin/scxctl restore >/dev/null 2>&1; then
            exit 0
          fi
          ${pkgs.coreutils}/bin/sleep 0.2
          _i=$((_i + 1))
        done
        exit 0
      '';
      depends-on = [ "scx-loader" ];
      restart = false;
      "log-type" = "buffer";
    };
  };
}
