# Mech：VirtualBox 宿主机（USB 直通需要 vboxusers 组）。
{ pkgs, ... }:
let
  # udev 规则走 services.udev.packages：/etc/udev/rules.d 本身是 udev
  # 模块生成的符号链接，直接往下面加文件会在只读 store 里建链接。
  vboxnet0UdevRules = pkgs.writeTextDir "etc/udev/rules.d/80-vboxnet0.rules" ''
    SUBSYSTEM=="net", ACTION=="add", ATTR{address}=="0a:00:27:00:00:00", NAME="vboxnet0"
  '';
in
{
  programs.virtualbox = {
    enableExtensionPack = true;
  };

  users.users.aohg.extraGroups = [ "vboxusers" ];

  # VBox 的 host-only 接口叫 vboxnet0（MAC 0a:00:27:00:00:00），但
  # systemd-udev 的 net naming 会按 MAC 把它重命名成 enx0a0027000000，
  # 于是 `vboxnet0` 服务看到的接口“不存在”。用 .link 文件钉住名字，
  # 再用一条 udev 规则兜底。
  environment.etc."systemd/network/10-vboxnet0.link".text = ''
    [Match]
    OriginalName=vboxnet0

    [Link]
    Name=vboxnet0
  '';
  services.udev.packages = [ vboxnet0UdevRules ];

  # vboxnet0 的 enable 在 config/startup/mech.nix 中声明；
  # 这里只保留接口命名与 udev 硬件规则。

  # impermanence 给 bind 目标建的父目录是 root:root，.var 会挡住用户
  # 在 ~/.var 下建东西（flatpak 只用 .var/app，但属主正确更稳）。
  dinit.tmpfiles.rules = [
    "z /home/aohg/.var 0755 aohg users -"
  ];
}
