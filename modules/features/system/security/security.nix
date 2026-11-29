{ den, ... }:
{
  den.aspects.security = {
    nixos = {
      security = {
        polkit.enable = true;
        rtkit.enable = true;
      };
      services.gnome.gnome-keyring.enable = true;

      local.persistence = {
        home.directories = [ ".local/share/keyrings" ];
        system.directories = [ "/var/lib/AccountsService" ];
      };
    };
  };
}
