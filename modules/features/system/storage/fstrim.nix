{ den, ... }:
{
  den.aspects.fstrim = {
    nixos = {
      services.fstrim = {
        enable = true;
        interval = "weekly";
      };
    };
  };
}
