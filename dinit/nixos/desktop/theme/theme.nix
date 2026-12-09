# 系统配置：主题的取值 + 系统级 GTK/dconf（对应原 systemd 配置的 theme.nix）。
{ ... }:
{
  # 原配置：把系统 profile 的 /share 全部链接出来。
  environment.pathsToLink = [ "/share" ];

  aohg.desktop.theme = {
    cursorTheme = "Bibata-Modern-Ice";
    cursorSize = 24;
    qtStyle = "darkly";
    qtFont = "苹方-简";
    qtFontFixed = "Maple Mono NL NF CN";
  };

  # GTK 窗口按钮布局通过 dconf profile 提供（原 home-manager 的
  # dconf.settings 迁移到 NixOS dconf profile）。
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/wm/preferences" = {
          button-layout = ":appmenu,minimize,maximize,close";
        };
      };
    }
  ];

  # GTK 的界面设置走系统级 settings.ini（XDG_CONFIG_DIRS=/etc/xdg）；
  # 主机层可以 lib.mkForce 覆盖（Legion 用它换点阵字体）。
  environment.etc = {
    "xdg/gtk-3.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Papirus
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=20
      gtk-font-name=苹方-简 10
    '';

    "xdg/gtk-4.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Papirus
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=20
      gtk-font-name=苹方-简 10
    '';
  };
  # 原 theme.nix + fonts.nix 的持久化条目。
  aohg.persistence.home.directories = [
    ".config/dconf"
    ".config/gtk-3.0"
    ".config/gtk-4.0"
    ".local/share/applications"
    ".local/share/color-schemes"
    ".local/share/icons"
    ".cache/fontconfig"
    ".config/fontconfig"
    ".local/share/fonts"
  ];
  aohg.persistence.home.files = [
    ".config/mimeapps.list"
    ".local/share/recently-used.xbel"
  ];
}
