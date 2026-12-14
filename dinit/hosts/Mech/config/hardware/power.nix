# 主机层：电源管理、调度器、交换。
{ ... }:
{
  services.scx-loader = {
    defaultSched = "scx_bpfland";
  };

  services.zram-swap = {
    memoryPercent = 50;
    algorithm = "lz4";
  };
    aohg.persistence.system.directories = [
      "/var/lib/power-profiles-daemon"
      "/var/lib/upower"
    ];
}
