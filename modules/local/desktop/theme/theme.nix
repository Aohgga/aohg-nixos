# 本地模块：主题（字体、光标、Qt/GTK 外观、环境变量）。
#
# 对外接口：aohg.desktop.theme.*；具体取值在系统配置（nixos/desktop/theme.nix）。
{
  config,
  lib,
  modules,
  pkgs,
  aohgPkgs,
  ...
}:
let
  cfg = config.aohg.desktop.theme;
in
{
  options.aohg.desktop.theme = {
    cursorTheme = lib.mkOption {
      type = lib.types.str;
      default = "Bibata-Modern-Ice";
      description = "XCURSOR_THEME (and the Qt cursor theme).";
    };

    cursorSize = lib.mkOption {
      type = lib.types.ints.positive;
      default = 24;
      description = "XCURSOR_SIZE.";
    };

    qtStyle = lib.mkOption {
      type = lib.types.str;
      default = "darkly";
      description = "QT_STYLE_OVERRIDE.";
    };

    qtFont = lib.mkOption {
      type = lib.types.str;
      default = "苹方-简";
      description = "qtengine UI font family.";
    };

    qtFontFixed = lib.mkOption {
      type = lib.types.str;
      default = "Maple Mono NL NF CN";
      description = "qtengine fixed-width font family.";
    };

    fontPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = with pkgs; [
        inter
        maple-mono.NL-NF-CN-unhinted
        nerd-fonts.zed-mono
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-cjk-serif
        noto-fonts-color-emoji
        aohgPkgs.unifontexmono
        aohgPkgs.wqy-bitmap-song
      ];
      description = "Programs providing the fonts used by the desktop.";
    };
  };

  config = {

  fonts = {
    enableDefaultPackages = false;
    packages = cfg.fontPackages;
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
    XCURSOR_THEME = cfg.cursorTheme;
    XCURSOR_SIZE = toString cfg.cursorSize;
    # 与原始配置的 environment.sessionVariables 保持一致
    EDITOR = "nvim";
    GTK_CSD = "0";
    GTK_USE_PORTAL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    # Intel Gen9.5（i5-8300H）的硬件解码走 iHD
    LIBVA_DRIVER_NAME = "iHD";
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
  security.pam.environment = {
    QT_QPA_PLATFORMTHEME.default = "qtengine";
    QT_STYLE_OVERRIDE.default = cfg.qtStyle;
    GTK3_MODULES.default = "${pkgs.kdePackages.kde-gtk-config}/lib/gtk-3.0/modules/libcolorreload-gtk-module.so";
    QT_PLUGIN_PATH.default =
      "/run/current-system/sw/lib/qt-6/plugins"
      + ":/run/current-system/sw/lib/qt-5.15.19/plugins"
      + ":/var/lib/flatpak/exports/lib/qt-6/plugins"
      + ":/var/lib/flatpak/exports/lib/qt-5.15.19/plugins"
      + ":/${config.users.users.aohg.home}/.local/share/flatpak/exports/lib/qt-6/plugins"
      + ":/${config.users.users.aohg.home}/.local/share/flatpak/exports/lib/qt-5.15.19/plugins";
    QML2_IMPORT_PATH.default = "/run/current-system/sw/lib/qt-6/qml";
  };

  environment.etc."xdg/qtengine/config.json".text = ''
    {
      "misc": {
        "cursorFlashTime": 1000,
        "dialogButtonBoxLayout": 2,
        "dialogTheme": "xdgdesktopportal",
        "keyboardScheme": 3,
        "menusHaveIcons": true,
        "mouseDoubleClickInterval": 400,
        "shortcutsForContextMenus": true,
        "singleClickActivate": false,
        "toolButtonStyle": 3,
        "uiEffects": 1,
        "wheelScrollLines": 3
      },
      "theme": {
        "colorScheme": "${config.users.users.aohg.home}/.local/share/color-schemes/noctalia.colors",
        "font": {
          "family": "${cfg.qtFont}",
          "size": 10,
          "weight": -1
        },
        "fontFixed": {
          "family": "${cfg.qtFontFixed}",
          "size": 10,
          "weight": -1
        },
        "iconTheme": "breeze-dark",
        "quickStyle": "org.kde.desktop",
        "style": "darkly"
      }
    }
  '';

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
    aohgPkgs.unifontexmono
    aohgPkgs.wqy-bitmap-song
  ];

  # 用户级主题（noctalia 模板、GTK/Qt 外观）：合并到这里，
  # 这样只有一个主题模块。
  aohg.home.users.aohg = (
    let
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
      xdg.config.files = {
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
  };
}
