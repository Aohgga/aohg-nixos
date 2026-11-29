{ den, ... }:
{
  den.aspects.fish = {
    homeManager = { osConfig, ... }: {
      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".cache/fish"
        ".config/fish"
        ".local/share/fish"
      ];
      programs.fish = {
        enable = true;
        functions = {
          fish_greeting = "";
        };
      };
    };
  };
}
