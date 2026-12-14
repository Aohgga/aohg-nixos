# 开机从 RTC 读一次系统时间（作为合并后的早期 oneshot rcboot 的一部分）。
{ config, lib, pkgs, ... }:
let
  inherit (lib)
    mkIf
    mkOption
    types
    ;
  cfg = config.aohg.services.hwclock;
in
{
  options.aohg.services.hwclock = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "开机时用 RTC 设置系统时间。";
    };

    package = mkOption {
      type = types.package;
      default = pkgs.util-linux;
      description = "提供 `hwclock` 的 util-linux 包。";
    };
  };

  config = mkIf cfg.enable {
    dinit.tasks.hwclock = {
      command = "${lib.getExe' cfg.package "hwclock"} --hctosys";
    };
    dinit.taskGroups.rcboot = [ "hwclock" ];
  };
}
