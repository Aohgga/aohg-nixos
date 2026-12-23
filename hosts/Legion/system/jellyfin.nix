# Legion：Jellyfin 媒体服务器（数据在 /data）。
{ config, ... }:
{
  aohg.services.jellyfin = {
    dinit-health.enable = true;
    enable = true;
    user = config.aohg.user.name;
    dataDir = "/data/jellyfin";
    cacheDir = "/data/jellyfin/cache";
    openFirewall = true;
  };
}
