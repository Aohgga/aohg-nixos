{ den, ... }:
{
  den.aspects.splayer-next = {
    homeManager = { osConfig, pkgs, ... }: {
      home.packages = [ pkgs.splayer-next ];
      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".config/SPlayer-Next"
      ];
    };
  };
}
