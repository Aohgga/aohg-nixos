# 用户模块：noctalia 主题层、GTK/Qt 外观。系统侧的 dconf / qt.enable 在 nixos/desktop/theme.nix。
{ config, lib, osConfig, pkgs, ... }:
let
  font = osConfig.local.fonts.gtk;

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

    [theme.templates.user.umbriel_gtk3]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk3-buttons-input.css"
    output_path = "$XDG_CONFIG_HOME/gtk-3.0/colors.css"
    # colors.css 触发 libcolorreload 重载，要排在 extras 之后渲染
    index       = 2
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-apply.sh\""

    [theme.templates.user.umbriel_gtk3_extras]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/gtk3-extras-input.css"
    output_path = "$XDG_CONFIG_HOME/gtk-3.0/colors-extras.css"
    index       = 1
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/gtk3-apply.sh\""

    [theme.templates.user.umbriel_firefox_buttons]
    input_path  = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons-input.css"
    output_path = "$XDG_CACHE_HOME/noctalia/umbriel-gtk/firefox-buttons.css"
    pre_hook    = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/firefox-input.sh\" > /dev/null"
    post_hook   = "bash \"$HOME/.config/noctalia/templates/umbriel-gtk/firefox-apply.sh\""
  '';
in
{
  packages = with pkgs; [
    adw-gtk3
    bibata-cursors
    darkly
    kdePackages.kconfig
    kdePackages.kwidgetsaddons
    papirus-icon-theme
    xrdb
  ];

  xdg.config.files = {
    "noctalia/config.toml".text = noctaliaConfig;

    # papirus 和 umbriel-gtk 的模板输入用本模块目录下的文件。这些文件含大量
    # ${...} 和会被 Nix 多行字符串缩进破坏的内容，统一用 .source 部署。
    "noctalia/templates/papirus-nixos/colors".source = ./papirus-nixos/colors;
    "noctalia/templates/papirus-nixos/apply.sh".source = ./papirus-nixos/apply.sh;
    "noctalia/templates/umbriel-gtk/gtk3-input.sh".source = ./umbriel-gtk/gtk3-input.sh;
    "noctalia/templates/umbriel-gtk/gtk3-apply.sh".source = ./umbriel-gtk/gtk3-apply.sh;
    "noctalia/templates/umbriel-gtk/gtk3-buttons.css".source = ./umbriel-gtk/gtk3-buttons.css;
    "noctalia/templates/umbriel-gtk/gtk3-extras.css".source = ./umbriel-gtk/gtk3-extras.css;
    "noctalia/templates/umbriel-gtk/gtk4-input.sh".source = ./umbriel-gtk/gtk4-input.sh;
    "noctalia/templates/umbriel-gtk/gtk4-apply.sh".source = ./umbriel-gtk/gtk4-apply.sh;
    "noctalia/templates/umbriel-gtk/gtk4-buttons.css".source = ./umbriel-gtk/gtk4-buttons.css;
    "noctalia/templates/umbriel-gtk/gtk4-extras.css".source = ./umbriel-gtk/gtk4-extras.css;
    "noctalia/templates/umbriel-gtk/firefox-input.sh".source = ./umbriel-gtk/firefox-input.sh;
    "noctalia/templates/umbriel-gtk/firefox-apply.sh".source = ./umbriel-gtk/firefox-apply.sh;
    "noctalia/templates/umbriel-gtk/firefox-buttons.css".source = ./umbriel-gtk/firefox-buttons.css;

    # GTK3 的界面设置。窗口按钮布局在 NixOS 侧的 programs.dconf 里。
    "gtk-3.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Papirus
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=20
      gtk-font-name=${font.name} ${toString font.size}
    '';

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
