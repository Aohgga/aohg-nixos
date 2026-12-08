# 本仓库每台机器都会装的基础 CLI 工具。
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    bashInteractive
    coreutils
    util-linux
    git
    curl
    iproute2
    iputils
    pciutils
    usbutils
    file
    less
    dnsutils
    gnused
    xdg-utils
    shared-mime-info
    _7zz
    diffutils
    nix-output-monitor
    nix-update
    nftables
    age
    nix-ld
    smartmontools
    # Noctalia 的歌词组件会调用 playerctl 和 python3 解释器；
    # 这些是运行时依赖，不会被某个模块自动拉进来。
    playerctl
    python3
    qemu_kvm
    scx-loader
    scx.rustscheds
    tack
    xrdb
  ];

  programs.fish.enable = true;
  programs.dconf.enable = true;

  environment.pathsToLink = [
    "/share"
    "/share/umbriel/effects"
    "/share/fcitx5"
    "/share/rime-data"
    "/share/icons"
    "/share/pixmaps"
  ];
}
