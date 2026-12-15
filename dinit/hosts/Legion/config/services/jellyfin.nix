# Legion 主机：Jellyfin 媒体服务器（数据在 /data）。
{ config, ... }:
{
  aohg.services.jellyfin = {
    user = config.aohg.user.name;
    dataDir = "/data/jellyfin";
    openFirewall = true;
  };
}
