# 系统配置：主题的取值 + 系统级主题实现（字体、GTK/dconf、PAM 环境、qtengine、home 文件）。
{ config, lib, pkgs, ... }:
let
  userHome = config.users.users.${config.aohg.home.primaryUser}.home;
  fontPackages = with pkgs; [
    inter
    maple-mono.NL-NF-CN-unhinted
    nerd-fonts.zed-mono
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
    liberation_ttf
    pkgs.unifontexmono
    pkgs.wqy-bitmap-song
  ];
in
{
  # 原配置：把系统 profile 的 /share 全部链接出来。
  environment.pathsToLink = [ "/share" ];


  # GTK 窗口按钮布局通过 dconf profile 提供（原 home-manager 的
  # dconf.settings 迁移到 NixOS dconf profile）。
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        # GTK_USE_PORTAL=1 时 GTK 通过 settings portal 从 dconf 取值，
        # 不会读取 /etc/xdg/gtk-*/settings.ini；这里保持两边一致。
        "org/gnome/desktop/interface" = {
          icon-theme = "Papirus";
          cursor-theme = "Bibata-Modern-Ice";
          cursor-size = lib.gvariant.mkInt32 20;
          font-name = "苹方-简 10";
        };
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


  fonts = {
    enableDefaultPackages = false;
    packages = fontPackages;
    fontconfig = {
      enable = true;
      hinting.enable = false;
      allowBitmaps = true;
      useEmbeddedBitmaps = true;
      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };
    };
  };

  environment.variables = {
    # 共享默认用 Mech 的 Bibata；Legion 在自己的 host 层覆盖成 miku。
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = toString 24;
    # 与原始配置的 environment.sessionVariables 保持一致
    EDITOR = "nvim";
    GTK_CSD = "0";
    GTK_USE_PORTAL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    FCITX_ADDON_DIRS = "/run/current-system/sw/lib/fcitx5";
  };

  # qtengine / GTK 主题变量必须走 pam_env：environment.variables 只写
  # /etc/profile（登录 shell），greetd -> turnstile -> umbriel 的图形会话
  # 不读它，Qt 应用就看不到 QT_QPA_PLATFORMTHEME。
  #
  # QT_PLUGIN_PATH 用系统 profile 的插件目录：qtengine 的
  # libqt6engine-plugin.so 由 pathsToLink=/lib 链接到
  # /run/current-system/sw/lib/qt-6/plugins/platformthemes（旧 systemd
  # 配置里 NixOS 的 qt 模块生成的就是这类路径），再加上 flatpak 导出的
  # 插件目录。qt-5.15.19 目录不存在也无害（Qt 会跳过）。
    aohg.pam.environment = {
      QT_QPA_PLATFORMTHEME.default = "qtengine";
      QT_STYLE_OVERRIDE.default = "darkly";
      XMODIFIERS.default = "@im=fcitx";
      GTK3_MODULES.default = "${pkgs.kdePackages.kde-gtk-config}/lib/gtk-3.0/modules/libcolorreload-gtk-module.so";
      QT_PLUGIN_PATH.default =
        "${pkgs.qt6Packages.fcitx5-with-addons}/lib/qt6/plugins"
      + ":/run/current-system/sw/lib/qt-6/plugins"
      + ":/run/current-system/sw/lib/qt-5.15.19/plugins"
      + ":/var/lib/flatpak/exports/lib/qt-6/plugins"
      + ":/var/lib/flatpak/exports/lib/qt-5.15.19/plugins"
      + ":${userHome}/.local/share/flatpak/exports/lib/qt-6/plugins"
      + ":${userHome}/.local/share/flatpak/exports/lib/qt-5.15.19/plugins";
    QML2_IMPORT_PATH.default = "/run/current-system/sw/lib/qt-6/qml";
  };

  programs.qtengine = {
    enable = true;
    config = {
      misc = {
        cursorFlashTime = 1000;
        dialogButtonBoxLayout = 2;
        dialogTheme = "xdgdesktopportal";
        keyboardScheme = 3;
        menusHaveIcons = true;
        mouseDoubleClickInterval = 400;
        shortcutsForContextMenus = true;
        singleClickActivate = false;
        toolButtonStyle = 3;
        uiEffects = 1;
        wheelScrollLines = 3;
      };
      theme = {
        colorScheme = "${userHome}/.local/share/color-schemes/noctalia.colors";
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
        iconTheme = "breeze-dark";
        quickStyle = "org.kde.desktop";
        style = "darkly";
      };
    };
  };

  # 主题相关包（GTK 主题、图标主题、光标和字体）放在这里，
  # 而不是单独的应用模块里。
  environment.systemPackages = with pkgs; [
    adw-gtk3
    darkly
    kdePackages.kde-gtk-config
    kdePackages.kconfig
    kdePackages.kwidgetsaddons
    papirus-icon-theme
    bibata-cursors
    xrdb
    maple-mono.NL-NF-CN-unhinted
  ] ++ [
    pkgs.unifontexmono
    pkgs.wqy-bitmap-song
  ];

  # 用户级主题（noctalia 模板、GTK/Qt 外观）：合并到这里，
  # 这样只有一个主题模块。
  aohg.home = (
    let
      # noctalia 的全局主题层：调色板来源 + 与具体部件无关的配色模板。
      # 各应用/输入法的模板（umbriel、fcitx5、wl-kbptr、swayimg…）用 lib.mkAfter
      # 追加到这个文件末尾，所以这里必须只有一份基础文本。
      noctaliaConfig = ''
        [theme]
        source = "wallpaper"

        [theme.templates]
        builtin_ids = ["btop", "gtk3", "gtk4", "kcolorscheme", "kitty", "luciole"]
        enable_builtin_templates = true

        # Papirus 文件夹配色
        [theme.templates.user.papirus_nixos]
        input_path  = "~/.config/noctalia/templates/papirus-nixos/colors"
        output_path = "~/.config/noctalia/templates/papirus-nixos/colors-final"
        # papirus 的 apply.sh 用 dirname "$0" 找同目录的 colors-final；
        # 单独复制到 store 会找不到它，所以继续走 ~/.config 下的链接。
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
        pre_hook    = "bash \"${../../../resources/themes/umbriel-gtk/gtk4-input.sh}\" > /dev/null"
        post_hook   = "bash \"${../../../resources/themes/umbriel-gtk/gtk4-apply.sh}\""

        # GTK3 窗口按钮。colors.css 触发 libcolorreload 重载。
        [theme.templates.user.umbriel_gtk3]
        input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk3-buttons-input.css"
        output_path = "$XDG_CONFIG_HOME/gtk-3.0/colors.css"
        pre_hook    = "bash \"${../../../resources/themes/umbriel-gtk/gtk3-input.sh}\" > /dev/null"
        post_hook   = "bash \"${../../../resources/themes/umbriel-gtk/gtk3-apply.sh}\""

        [theme.templates.user.umbriel_firefox_buttons]
        input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons-input.css"
        output_path = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons.css"
        pre_hook    = "bash \"${../../../resources/themes/umbriel-gtk/firefox-input.sh}\" > /dev/null"
        post_hook   = "bash \"${../../../resources/themes/umbriel-gtk/firefox-apply.sh}\""

        ${
          lib.optionalString (config.networking.hostName == "tb321fu") ''
            # ktz8866 cannot be auto-associated with the DSI-1 connector on this
            # platform; without an explicit mapping Noctalia reports "brightness control
            # unavailable".
            [brightness.monitor.DSI-1]
            backlight_device = "ktz8866-backlight"
          ''
        }

      '';
    in
    {
      xdg.config.files = {
        "noctalia/config.toml".text = noctaliaConfig;

        # papirus 和 umbriel-gtk 的模板输入用本模块目录下的文件。这些文件含大量
        # ${...} 和会被 Nix 多行字符串缩进破坏的内容，统一用 .source 部署。
        "noctalia/templates/papirus-nixos/colors".source = ../../../resources/themes/papirus-nixos/colors;
        "noctalia/templates/papirus-nixos/apply.sh".source = ../../../resources/themes/papirus-nixos/apply.sh;
        "noctalia/templates/umbriel-gtk/gtk3-input.sh".source = ../../../resources/themes/umbriel-gtk/gtk3-input.sh;
        "noctalia/templates/umbriel-gtk/gtk3-apply.sh".source = ../../../resources/themes/umbriel-gtk/gtk3-apply.sh;
        "noctalia/templates/umbriel-gtk/gtk3-buttons.css".source = ../../../resources/themes/umbriel-gtk/gtk3-buttons.css;
        "noctalia/templates/umbriel-gtk/gtk4-input.sh".source = ../../../resources/themes/umbriel-gtk/gtk4-input.sh;
        "noctalia/templates/umbriel-gtk/gtk4-apply.sh".source = ../../../resources/themes/umbriel-gtk/gtk4-apply.sh;
        "noctalia/templates/umbriel-gtk/gtk4-buttons.css".source = ../../../resources/themes/umbriel-gtk/gtk4-buttons.css;
        "noctalia/templates/umbriel-gtk/firefox-input.sh".source = ../../../resources/themes/umbriel-gtk/firefox-input.sh;
        "noctalia/templates/umbriel-gtk/firefox-apply.sh".source = ../../../resources/themes/umbriel-gtk/firefox-apply.sh;
        "noctalia/templates/umbriel-gtk/firefox-buttons.css".source = ../../../resources/themes/umbriel-gtk/firefox-buttons.css;
        "noctalia/templates/umbriel-palette/umbriel.toml".source = ../../../resources/themes/umbriel-palette/umbriel.toml;

        # Darkly（qtengine 的 Qt 风格引擎）的圆角跟随 umbriel 的实际配置：
        # Legion 在 host 层把 corner_radius 覆盖成 1，Mech 用共享的 13。
        "darklyrc".text = ''
          [Common]
          ButtonHeight=1
          CornerRadius=${
            toString (lib.attrByPath [ "programs" "umbriel" "settings" "appearance" "corner_radius" ] 13 config)
          }

          [Style]
          NoOutline=true
          OpaqueInactiveWindows=true
          RoundedRubberBandFrame=false
        '';
      };

      # Qt6 的 xcb 光标实现（libxcb-cursor）不读 XCURSOR_THEME，只认 Xcursor.theme
      # 资源，缺失时回退到 default 主题；建 default 继承 gtk 的光标主题。
      xdg.data.files = {
        "icons/default/index.theme".text = ''
          [Icon Theme]
          Inherits=Bibata-Modern-Ice
        '';
        "icons/Bibata-Modern-Ice".source = "${pkgs.bibata-cursors}/share/icons/Bibata-Modern-Ice";
        "themes/adw-gtk3".source = "${pkgs.adw-gtk3}/share/themes/adw-gtk3";
      };
    }
  );
}
