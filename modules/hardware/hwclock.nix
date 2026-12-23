# 通用 RTC 初始化接口；由 dinit 的 hwclock 任务完成。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.services.hwclock;
in
{
  options.aohg.services.hwclock = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "开机时用 RTC 设置系统时间。";
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.util-linux;
      description = "提供 `hwclock` 的 util-linux 包。";
    };
  };

  config =
    lib.mkIf cfg.enable {
      dinit.tasks.hwclock = {
        command = "${lib.getExe' cfg.package "hwclock"} --hctosys";
      };
      dinit.taskGroups.rcboot = [ "hwclock" ];
    };
}
