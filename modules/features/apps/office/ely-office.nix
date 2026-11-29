{ den, ... }:
{
  den.aspects.ely-office = {
    homeManager = { osConfig, ... }: {
      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".local/lib/ely-office"
        ".local/share/ElyOffice"
      ];
    };
  };
}
