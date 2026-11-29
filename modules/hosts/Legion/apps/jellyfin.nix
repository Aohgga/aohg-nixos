{ den, ... }:
{
  den.aspects.LegionJellyfin = {
    nixos = { config, ... }: {
      services.jellyfin = {
        enable = true;
        user = config.local.primaryUser.name;
        dataDir = "/data/jellyfin";
        cacheDir = "/data/jellyfin/cache";
        openFirewall = true;
      };
    };
  };
}
