{ config, ... }:
{
  services.jellyfin = {
    enable = true;
    user = config.aohg.primaryUser.name;
    dataDir = "/data/jellyfin";
    cacheDir = "/data/jellyfin/cache";
    openFirewall = true;
  };
}
