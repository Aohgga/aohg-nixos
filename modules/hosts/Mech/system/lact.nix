{ den, ... }:
{
  den.aspects.MechLact = {
    nixos = {
      services.lact.enable = true;

      local.persistence = {
        home.directories = [ ".config/lact" ];
        system.directories = [ "/etc/lact" ];
      };
    };
  };
}
