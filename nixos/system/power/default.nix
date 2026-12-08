# 共享：system/power.nix —— 电源/调度器/交换，全部通过选项配置。
{ ... }:
{
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.smartd.enable = true;

  # sched_ext BPF 调度器（NixOS 配置用的是 scx_bpfland）。
  services.scx-loader = {
    enable = true;
    defaultSched = "scx_bpfland";
  };

  # zram swap：RAM 的 50%，lz4（与 NixOS 的 zramSwap 设置相同）。
  services.zram-swap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "lz4";
  };
}
