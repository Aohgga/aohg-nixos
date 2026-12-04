{ ... }:
{
  security = {
    polkit.enable = true;
    rtkit.enable = true;
  };
  services.gnome.gnome-keyring.enable = true;

  aohg.persistence.home.directories = [
    ".local/share/keyrings"
    {
      directory = ".ssh";
      mode = "0700";
    }
  ];

  aohg.persistence.system.directories = [ "/etc/ssh" ];
}
