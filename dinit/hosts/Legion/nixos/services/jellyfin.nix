# Legion 主机：Jellyfin 媒体服务器（数据在 /data）。
{ ... }:
{
  aohg.services.jellyfin = {
    enable = true;
    user = "aohg";
    dataDir = "/data/jellyfin";
  };
}
