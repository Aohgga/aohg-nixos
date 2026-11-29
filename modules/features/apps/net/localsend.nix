{ den, ... }:
{
  den.aspects.localsend = {
    nixos = {
      programs.localsend = {
        enable = true;
        openFirewall = true;
      };

      local.persistence.home.directories = [ ".local/share/org.localsend.localsend_app" ];
    };
  };
}
