# 系统配置：umbriel 会话（系统级 XDG portal 与 umbriel 用户配置片段）。
{ pkgs, luciolePkg, ... }:
{
  imports = [ ./umbriel ];

  # portal 与 umbriel 会话绑定（原来放在 system/audio 里，归属不对；
  # 原 systemd 配置由 umbriel 的 NixOS 模块提供这些）。
  xdg.sounds.enable = true;

  xdg.portal = {
    enable = true;
    portals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-umbriel
      luciolePkg
    ];
  };

  environment.etc."xdg/xdg-desktop-portal/portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=luciole
  '';

  environment.etc."xdg/xdg-desktop-portal/umbriel-portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=luciole
  '';
  aohg.persistence.home.directories = [
    ".cache/noctalia"
    ".config/noctalia"
    ".config/umbriel"
    ".local/state/noctalia"
  ];
}
