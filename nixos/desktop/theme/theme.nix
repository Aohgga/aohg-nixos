# Legion 主机：desktop/theme.nix
{
  config,
  lib,
  modules,
  pkgs,
  aohgPkgs,
  qtenginePkg,
  ...
}:
{
  environment.variables.GTK3_MODULES = "${pkgs.kdePackages.kde-gtk-config}/lib/gtk-3.0/modules/libcolorreload-gtk-module.so";

  fonts = {
    enableDefaultPackages = false;
    packages = with pkgs; [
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
    GTK_IM_MODULE = "fcitx";
    QT_IM_MODULE = "fcitx";
    XMODIFIERS = "@im=fcitx";
    SDL_IM_MODULE = "fcitx";
    XCURSOR_THEME = "miku-cursor-linux";
    XCURSOR_SIZE = "24";
    # 与原始配置的 environment.sessionVariables 保持一致
    EDITOR = "nvim";
    GTK_CSD = "0";
    GTK_USE_PORTAL = "1";
    MOZ_ENABLE_WAYLAND = "1";
    # Intel Gen9.5（i5-8300H）的硬件解码走 iHD
    LIBVA_DRIVER_NAME = "iHD";
    FCITX_ADDON_DIRS = "/run/current-system/sw/lib/fcitx5";
    http_proxy = "http://127.0.0.1:7890";
    https_proxy = "http://127.0.0.1:7890";
    all_proxy = "socks5://127.0.0.1:7890";
    no_proxy = "127.0.0.1,localhost,::1,192.168.0.0/16";
    QT_QPA_PLATFORMTHEME = "qtengine";
    QT_STYLE_OVERRIDE = "darkly";
    QT_PLUGIN_PATH = "${qtenginePkg}/lib/qt-6/plugins:${qtenginePkg}/lib/qt-5.15.19/plugins";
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
        "colorScheme": "/home/aohg/.local/share/color-schemes/noctalia.colors",
        "font": {
          "family": "WenQuanYi WenQuanYi Bitmap Song",
          "size": 12,
          "weight": -1
        },
        "fontFixed": {
          "family": "Terminess Nerd Font",
          "size": 12,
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
    papirus-icon-theme
    bibata-cursors
    nerd-fonts.terminess-ttf
    maple-mono.NL-NF-CN-unhinted
  ] ++ [
    aohgPkgs.miku-cursors
    aohgPkgs.unifontexmono
    aohgPkgs.wqy-bitmap-song
  ];

  # 用户级主题（noctalia 模板、GTK/Qt 外观）：合并到这里，
  # 这样只有一个主题模块。
  hjem.users.aohg = (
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
}
