# 系统配置：umbriel 会话（系统级 XDG portal 与 umbriel 用户配置片段）。
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./umbriel ];

  environment.systemPackages = with pkgs; [
    gcc
    coreutils
  ];

  programs.noctalia.enable = true;
  programs.noctalia.dinit.enable = true;
  programs.umbriel.enable = true;

  # portal 与 umbriel 会话绑定（原来放在 system/audio 里，归属不对；
  # 原 systemd 配置由 umbriel 的 NixOS 模块提供这些）。
  xdg.sounds.enable = true;

  xdg.portal.enable = true;
  aohg.portal.portals = [
    pkgs.xdg-desktop-portal-gtk
  ];

  environment.etc."xdg/xdg-desktop-portal/portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=${config.aohg.portal.fileChooser}
  '';

  environment.etc."xdg/xdg-desktop-portal/umbriel-portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=${config.aohg.portal.fileChooser}
  '';
  aohg.persistence.home.directories = [
    ".cache/noctalia"
    ".config/noctalia"
    ".config/umbriel"
    ".local/state/noctalia"
  ]
  ++ lib.optionals (config.networking.hostName == "Mech") [
    ".local/share/backgrounds"
  ];
}
