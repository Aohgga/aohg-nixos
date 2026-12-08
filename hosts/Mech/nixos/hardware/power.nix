# 主机层：电源管理、调度器、交换。
{ ... }:
{
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.smartd.enable = true;

  services.scx-loader = {
    enable = true;
    defaultSched = "scx_bpfland";
  };

  services.zram-swap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "lz4";
  };
    aohg.persistence.system.directories = [
      "/var/lib/power-profiles-daemon"
      "/var/lib/upower"
    ];
}
