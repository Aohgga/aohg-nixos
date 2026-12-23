# Legion 的电源管理配置（共享）。
{ ... }:
{
  aohg.hardware.power = {
    scx = {
      enable = true;
      defaultSched = "scx_bpfland";
    };
    zram = {
      enable = true;
      memoryPercent = 50;
      algorithm = "lz4";
      priority = 5;
    };
  };
}
