# Legion 主机：XDG 用户目录指向数据盘 /data（tmpfs home）。
{ config, ... }:
{
  aohg.services.xdg-data-dirs = {
    user = config.aohg.user.name;
    dataDir = "/data";
  };
}
