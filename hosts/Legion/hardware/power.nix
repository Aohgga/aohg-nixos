# Legion 的电源管理配置（共享）。
{ ... }:
{
  services.scx-loader = {
    enable = true;
    config.default_sched = "scx_bpfland";
  };
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "lz4";
    priority = 5;
  };
}
