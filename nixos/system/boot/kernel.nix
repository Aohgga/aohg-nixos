# Linux 内核：始终跟踪最新的上游版本（而不是 LTS 分支）。
#
# ntsync 是 Proton/Wine 需要的 NT 同步原语；下面三项 sysctl 在旧 systemd
# 配置里属于共享 boot 模块（游戏兼容与内存行为），迁移时丢了。
{ pkgs, ... }:
{
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # ntsync：Proton/Wine 需要的 NT 同步原语。
  boot.kernelModules = [ "ntsync" ];

  boot.kernel.sysctl = {
    "kernel.split_lock_mitigate" = 0;
    "vm.max_map_count" = 2147483642;
    "vm.swappiness" = 100;
  };
}
