{ inputs, config, lib, pkgs, ... }:
let
  user = config.aohg.primaryUser.name;

  # noctalia 的全局主题层：调色板来源 + 与具体部件无关的配色模板。
  # 各应用/输入法的模板（umbriel、fcitx5、wl-kbptr、swayimg…）用 lib.mkAfter
  # 追加到这个文件末尾，所以这里必须只有一份基础文本。
  noctaliaConfig = ''
    [theme]
    source = "wallpaper"

    # Papirus 文件夹配色
    [theme.templates.user.papirus_nixos]
    input_path  = "~/.config/noctalia/templates/papirus-nixos/colors"
    output_path = "~/.config/noctalia/templates/papirus-nixos/colors-final"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/papirus-nixos/apply.sh\""

    # 自定义 umbriel 调色板模板。Noctalia 先渲染内置模板、再渲染用户模板，
    # 所以这份输出会覆盖内置 umbriel 模板写出的 noctalia.toml。
    [theme.templates.user.umbriel_palette]
    input_path  = "$XDG_CONFIG_HOME/noctalia/templates/umbriel-palette/umbriel.toml"
    output_path = "$XDG_CONFIG_HOME/umbriel/noctalia.toml"

    # umbriel 的窗口按钮样式模板。input 由 pre_hook 从 umbriel 的 config.toml
    # 生成到缓存目录，再由 noctalia 渲染并应用到 gtk-3.0 / gtk-4.0。
    [theme.templates.user.umbriel_gtk4]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk4-input.css"
    output_path = "$XDG_CONFIG_HOME/gtk-4.0/umbriel.css"
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk4-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk4-apply.sh\""

    [theme.templates.user.umbriel_gtk4_extras]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk4-extras-input.css"
    output_path = "$XDG_CONFIG_HOME/gtk-4.0/umbriel-extras.css"
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk4-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk4-apply.sh\""

    # GTK3 窗口按钮。colors.css 触发 libcolorreload 重载。
    [theme.templates.user.umbriel_gtk3]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk3-buttons-input.css"
    output_path = "$XDG_CONFIG_HOME/gtk-3.0/colors.css"
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-apply.sh\""

    [theme.templates.user.umbriel_firefox_buttons]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons-input.css"
    output_path = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons.css"
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/firefox-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/firefox-apply.sh\""

    # appimage-manager 的配色模板：noctalia 渲染到应用自己的 colors.toml，
    # 应用启动时读取，并在运行时跟随文件变化。
    [theme.templates.user.appimage_manager_colors]
    input_path  = "~/.config/noctalia/templates/appimage-manager/colors.toml"
    output_path = "$XDG_CONFIG_HOME/appimage-manager/colors.toml"
  '';
in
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

  hjem.users.${user}.xdg = {
    config.files = {
      "noctalia/config.toml".text = noctaliaConfig;

      # papirus 和 umbriel-gtk 的模板输入用本模块目录下的文件。这些文件含大量
      # ${...} 和会被 Nix 多行字符串缩进破坏的内容，统一用 .source 部署。
      "noctalia/templates/papirus-nixos/colors".source = ./papirus-nixos/colors;
      "noctalia/templates/papirus-nixos/apply.sh".source = ./papirus-nixos/apply.sh;
      "noctalia/templates/umbriel-gtk/gtk3-input.sh".source = ./umbriel-gtk/gtk3-input.sh;
      "noctalia/templates/umbriel-gtk/gtk3-apply.sh".source = ./umbriel-gtk/gtk3-apply.sh;
      "noctalia/templates/umbriel-gtk/gtk3-buttons.css".source = ./umbriel-gtk/gtk3-buttons.css;
      "noctalia/templates/umbriel-gtk/gtk4-input.sh".source = ./umbriel-gtk/gtk4-input.sh;
      "noctalia/templates/umbriel-gtk/gtk4-apply.sh".source = ./umbriel-gtk/gtk4-apply.sh;
      "noctalia/templates/umbriel-gtk/gtk4-buttons.css".source = ./umbriel-gtk/gtk4-buttons.css;
      "noctalia/templates/umbriel-gtk/gtk4-extras.css".source = ./umbriel-gtk/gtk4-extras.css;
      "noctalia/templates/umbriel-gtk/firefox-input.sh".source = ./umbriel-gtk/firefox-input.sh;
      "noctalia/templates/umbriel-gtk/firefox-apply.sh".source = ./umbriel-gtk/firefox-apply.sh;
      "noctalia/templates/umbriel-gtk/firefox-buttons.css".source = ./umbriel-gtk/firefox-buttons.css;
      "noctalia/templates/umbriel-palette/umbriel.toml".source = ./umbriel-palette/umbriel.toml;
      "noctalia/templates/appimage-manager/colors.toml".source = ./appimage-manager/colors.toml;

      # Darkly（qtengine 的 Qt 风格引擎）的圆角跟随 umbriel 的实际配置：
      # Legion 在 host 层把 corner_radius 覆盖成 1，Mech 用共享的 13。
      "darklyrc".text = ''
        [Common]
        ButtonHeight=1
        CornerRadius=${
          toString (
            lib.attrByPath
              [ "hjem" "users" "${user}" "programs" "umbriel" "settings" "appearance" "corner_radius" ]
              13 config
          )
        }

        [Style]
        NoOutline=true
        OpaqueInactiveWindows=true
        RoundedRubberBandFrame=false
      '';
    };

    # Qt6 的 xcb 光标实现（libxcb-cursor）不读 XCURSOR_THEME，只认 Xcursor.theme
    # 资源，缺失时回退到 default 主题；建 default 继承 gtk 的光标主题。
    data.files = {
      "icons/default/index.theme".text = ''
        [Icon Theme]
        Inherits=Bibata-Modern-Ice
      '';
      "icons/Bibata-Modern-Ice".source = "${pkgs.bibata-cursors}/share/icons/Bibata-Modern-Ice";
      "themes/adw-gtk3".source = "${pkgs.adw-gtk3}/share/themes/adw-gtk3";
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
