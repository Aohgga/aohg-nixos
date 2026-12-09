{ inputs, config, pkgs, ... }:
{
  imports = [ inputs.qtengine.nixosModules.default ];
  environment.pathsToLink = [ "/share" ];

  # GTK 的窗口按钮布局原本由 home-manager 的 dconf.settings 写入用户库；
  # 现在用 NixOS 的 dconf profile，登录后由 dconf 服务提供。
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/wm/preferences" = {
          button-layout = ":appmenu,minimize,maximize,close";
        };
      };
    }
  ];

  # Qt 的样式选择：home-manager 的 qt.enable 只设了 QT_STYLE_OVERRIDE 和插件路径，
  # 这里用 NixOS 的 qt.enable 拿到插件路径，样式名单独写。
  qt.enable = true;
  environment.sessionVariables.QT_STYLE_OVERRIDE = "darkly";
  # GTK 的界面设置走系统级 settings.ini（XDG_CONFIG_DIRS=/etc/xdg），
  # 用户目录里的同名文件仍然覆盖它。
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

  environment.systemPackages = with pkgs; [
    adw-gtk3
    bibata-cursors
    darkly
    kdePackages.kconfig
    kdePackages.kde-gtk-config
    kdePackages.kwidgetsaddons
    papirus-icon-theme
    xrdb
  ];

  environment.sessionVariables.GTK3_MODULES = "${pkgs.kdePackages.kde-gtk-config}/lib/gtk-3.0/modules/libcolorreload-gtk-module.so";

  programs.qtengine = {
    enable = true;
    config = {
      theme = {
        colorScheme = "${
          config.users.users.${config.aohg.primaryUser.name}.home
        }/.local/share/color-schemes/noctalia.colors";
        iconTheme = "breeze-dark";
        style = "darkly";
        quickStyle = "org.kde.desktop";
        font = {
          family = "苹方-简";
          size = 10;
          weight = -1;
        };
        fontFixed = {
          family = "Maple Mono NL NF CN";
          size = 10;
          weight = -1;
        };
      };
      misc = {
        singleClickActivate = false;
        menusHaveIcons = true;
        shortcutsForContextMenus = true;
        # 文件对话框交给系统的 xdg-desktop-portal 实现。
        dialogTheme = "xdgdesktopportal";
        dialogButtonBoxLayout = 2;
        keyboardScheme = 3;
        uiEffects = 1;
        toolButtonStyle = 3;
      };
    };
  };

  aohg.persistence.home.directories = [
    ".config/dconf"
    ".config/gtk-3.0"
    ".config/gtk-4.0"
    ".local/share/applications"
    ".local/share/color-schemes"
    ".local/share/icons"
  ];

  aohg.persistence.home.files = [
    ".config/mimeapps.list"
    ".local/share/recently-used.xbel"
  ];
}
