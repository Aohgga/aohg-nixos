# Legion：Jellyfin 媒体服务器（数据在 /data）。
{ ... }:
{
  services.jellyfin = {
    enable = true;
    user = "aohg";
    dataDir = "/data/jellyfin";
    cacheDir = "/data/jellyfin/cache";
    openFirewall = true;
  };
}
