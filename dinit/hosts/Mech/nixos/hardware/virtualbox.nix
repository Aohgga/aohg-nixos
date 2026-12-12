# Mech：VirtualBox 宿主机（USB 直通需要 vboxusers 组）。
{ config, pkgs, ... }:
let
  # udev 规则走 services.udev.packages：/etc/udev/rules.d 本身是 udev
  # 模块生成的符号链接，直接往下面加文件会在只读 store 里建链接。
  vboxnet0UdevRules = pkgs.writeTextDir "etc/udev/rules.d/80-vboxnet0.rules" ''
    SUBSYSTEM=="net", ACTION=="add", ATTR{address}=="0a:00:27:00:00:00", NAME="vboxnet0"
  '';
in
{
  programs.virtualbox = {
    enable = true;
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

  # 旧 systemd 配置用 virtualisation.virtualbox.host.addNetworkInterface
  # 自动建 vboxnet0（虚拟机 host-only 网络）；框架没有这段。
  # 和旧 unit 一样只调用 hostonlyif create（IP 由 VBox 自己配 192.168.56.1），
  # 接口由 vboxnetadp 异步创建，所以这里等它出现再 up；等不到就让服务
  # 失败，而不是“成功但接口不存在”。
  dinit.services.vboxnet0 = {
    type = "scripted";
    command = pkgs.writeShellScript "vboxnet0" ''
      if [ ! -e /sys/class/net/vboxnet0 ]; then
        ${config.programs.virtualbox.package}/bin/VBoxManage hostonlyif create || true
      fi
      i=0
      while [ ! -e /sys/class/net/vboxnet0 ] && [ "$i" -lt 60 ]; do
        i=$((i + 1))
        ${pkgs.coreutils}/bin/sleep 0.5
      done
      ${pkgs.iproute2}/bin/ip link set vboxnet0 up 2>/dev/null || true
      ${pkgs.iproute2}/bin/ip link show vboxnet0 >/dev/null 2>&1
    '';
    depends-on = [
      "rcboot"
      "udev-settle"
    ];
    restart = false;
    "log-type" = "buffer";
  };

  # impermanence 给 bind 目标建的父目录是 root:root，.var 会挡住用户
  # 在 ~/.var 下建东西（flatpak 只用 .var/app，但属主正确更稳）。
  dinit.tmpfiles.rules = [
    "z /home/aohg/.var 0755 aohg users -"
  ];
}
