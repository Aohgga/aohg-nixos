# Legion 主机：XDG 用户目录指向数据盘 /data（tmpfs home）。
{ ... }:
{
  aohg.services.xdg-data-dirs = {
    enable = true;
    user = "aohg";
    dataDir = "/data";
  };
}
