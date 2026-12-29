{ lib, ... }:
{
  # 平板的 GTK 光标保持 24；其余主题值沿用共享 theme。
  environment.etc = {
    "xdg/gtk-3.0/settings.ini".text = lib.mkForce ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Yaru-dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=24
      gtk-font-name=苹方-简 10
    '';

    "xdg/gtk-4.0/settings.ini".text = lib.mkForce ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Yaru-dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=24
      gtk-font-name=苹方-简 10
    '';
  };

  # 光标大小在 settings portal 下也需单独覆盖。
  programs.dconf.profiles.user.databases = lib.mkBefore [
    {
      settings = {
        "org/gnome/desktop/interface" = {
          cursor-size = lib.gvariant.mkInt32 24;
        };
      };
    }
  ];
}
