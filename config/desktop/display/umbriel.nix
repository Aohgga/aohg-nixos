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
    playerctl
    python3
    wireplumber
  ];

  programs = {
    umbriel.enable = true;
    noctalia = {
      enable = true;
      dinit.enable = true;
    };
  };

  # portal 与 umbriel 会话绑定（原来放在 system/audio 里，归属不对；
  # 原 systemd 配置由 umbriel 的 NixOS 模块提供这些）。
  xdg.sounds.enable = true;

  xdg.portal.enable = true;
  xdg.portal.extraPortals = [
    pkgs.xdg-desktop-portal-gtk
  ];

  xdg.portal.config = {
    common.default = [ "gtk" ];
    umbriel.default = [ "gtk" ];
  };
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
