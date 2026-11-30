{
  security = {
    polkit.enable = true;
    rtkit.enable = true;
  };
  services.gnome.gnome-keyring.enable = true;
}
