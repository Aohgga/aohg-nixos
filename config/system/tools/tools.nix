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
    smartmontools
    qemu_kvm
    tack
    xrdb
  ];


  environment.pathsToLink = [
    # GIO/GTK 通过 XDG MIME 数据库识别文件类型；shared-mime-info 已在
    # systemPackages 中，不链接 /share/mime 时所有文件都会被识别为 octet-stream，
    # 缩略图等依赖 MIME 的功能会静默失效。
    "/share/mime"
    "/share/umbriel/effects"
    "/share/fcitx5"
    "/share/rime-data"
    "/share/icons"
    "/share/pixmaps"
  ];

  # 合并后的 share/mime 只有各包的 XML 定义；必须重编译出 mime.cache，
  # 否则 GIO 仍会把 PNG/JPEG 当成 application/octet-stream。
  environment.extraSetup = ''
    if [ -x "$out/bin/update-mime-database" ] && [ -d "$out/share/mime" ]; then
      "$out/bin/update-mime-database" "$out/share/mime"
    fi
  '';

}
