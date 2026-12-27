# 共享桌面输入配置：输入法、xdg 用户配置和输入设备 udev 规则。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  umbrielCorner = config.aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings.appearance.corner_radius;
  fcitxSvg = name:
    builtins.replaceStrings
      [ "__UMBRIEL_CORNER_RADIUS__" ]
      [ (toString umbrielCorner) ]
      (builtins.readFile ../../../resources/themes/fcitx5-mellow/${name});
in
{
  # 上游 i18n.inputMethod 选项配置。
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.addons = [
      (pkgs.fcitx5-rime.override {
        rimeDataPkgs = [ pkgs.rime-ice ];
      })
    ];
  };

  # Steam 控制器 udev 规则由 modules/hardware/steam-hardware.nix 全局提供。
  services.udev.packages = [ pkgs.libinput ];

  aohg.home.xdg = {
    # rime 的文件配置；fcitx5 自己的选项留给 fcitx5-configtool，这里只补默认方案。
    data.files."fcitx5/rime/default.custom.yaml".text = ''
      patch:
        __include: rime_ice_suggestion:/
    '';

    # fcitx5-mellow 主题。分别生成浅色和深色两套主题，apply.sh 会切到
    # classicui.conf 的 Theme/DarkTheme 并启用 UseDarkTheme。模板输入文件放在
    # 本模块目录下；注册项追加到 theme.nix 写的 noctalia 配置末尾，同
    # wl-kbptr/swayimg 的做法。
    config.files = {
      "noctalia/config.toml".text = lib.mkAfter ''
        [theme.templates.user.fcitx5_mellow_light_conf]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/theme-light.conf"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-light/theme.conf"
        # apply.sh 要 sed 两套主题的 SVG 圆角，必须等它们渲染完；index 是全局升序，
        # 不设就是 0。hook_async 默认 true，这里改同步，确保 templates-apply 返回时已生效。
        index       = 3
        hook_async  = false
        # 圆角值直接取 Nix 配置（Legion=1，Mech=13）。apply.sh 运行在
        # 主题模板的 post_hook 里，重启时不能保证 ~/.config/umbriel/config.toml
        # 的 aohg.home 链接已经就位；传值比运行时读 TOML 可靠。
        post_hook   = "bash \"${../../../resources/themes/fcitx5-mellow/apply.sh}\" ${toString umbrielCorner}"

        [theme.templates.user.fcitx5_mellow_dark_conf]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/theme-dark.conf"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-dark/theme.conf"
        index       = 4
        hook_async  = false
        post_hook   = "bash \"${../../../resources/themes/fcitx5-mellow/apply.sh}\" ${toString umbrielCorner}"

        [theme.templates.user.fcitx5_mellow_light_panel]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/panel-light.svg"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-light/panel.svg"

        [theme.templates.user.fcitx5_mellow_light_highlight]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/highlight-light.svg"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-light/highlight.svg"

        [theme.templates.user.fcitx5_mellow_dark_panel]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/panel-dark.svg"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-dark/panel.svg"

        [theme.templates.user.fcitx5_mellow_dark_highlight]
        input_path  = "~/.config/noctalia/templates/fcitx5-mellow/highlight-dark.svg"
        output_path = "$XDG_DATA_HOME/fcitx5/themes/noctalia-mellow-dark/highlight.svg"
      '';

      # theme-*.conf 是 KConfig 格式，段名前的空格会让 fcitx5 解析失败，所以这些文件
      # 用 .source 部署，不内联到 Nix 多行字符串里。panel/highlight 的圆角
      # 直接写进输入模板：Noctalia 在模板输出没变化时会跳过 post_hook，不能
      # 靠 apply.sh 改 SVG。
      "noctalia/templates/fcitx5-mellow/theme-light.conf".source = ../../../resources/themes/fcitx5-mellow/theme-light.conf;
      "noctalia/templates/fcitx5-mellow/theme-dark.conf".source = ../../../resources/themes/fcitx5-mellow/theme-dark.conf;
      "noctalia/templates/fcitx5-mellow/panel-light.svg".text = fcitxSvg "panel-light.svg";
      "noctalia/templates/fcitx5-mellow/highlight-light.svg".text = fcitxSvg "highlight-light.svg";
      "noctalia/templates/fcitx5-mellow/panel-dark.svg".text = fcitxSvg "panel-dark.svg";
      "noctalia/templates/fcitx5-mellow/highlight-dark.svg".text = fcitxSvg "highlight-dark.svg";
      "noctalia/templates/fcitx5-mellow/apply.sh".source = ../../../resources/themes/fcitx5-mellow/apply.sh;
    };
  };
  aohg.persistence.home.directories = [
    ".config/fcitx5"
    ".local/share/fcitx5"
  ];
}
