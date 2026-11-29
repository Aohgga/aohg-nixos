{ den, ... }:
{
  den.aspects.MechJellyfinMpvShim = {
    homeManager = { config, osConfig, pkgs, ... }:
      {
        home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
          ".config/jellyfin-mpv-shim"
        ];
        home.packages = [ pkgs.jellyfin-mpv-shim ];
        xdg.configFile."jellyfin-mpv-shim/mpv.conf".text = config.xdg.configFile."mpv/mpv.conf".text;
      };
  };
}
