# Legion 主机：services/media.nix
{
  config,
  jellyfinPkg,
  ...
}:
{
  dinit.services.jellyfin = {
    type = "process";
    command = "${jellyfinPkg}/bin/jellyfin --datadir /data/jellyfin --configdir /data/jellyfin/config --cachedir /data/jellyfin/cache --logdir /data/jellyfin/log";
    run-as = "aohg";
    "working-dir" = "/data/jellyfin";
    depends-on = [ "local-fs" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

}
