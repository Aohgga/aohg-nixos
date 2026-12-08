# Mech：VirtualBox 宿主机（USB 直通需要 vboxusers 组）。
{ config, pkgs, ... }:
{
  programs.virtualbox = {
    enable = true;
    enableExtensionPack = true;
  };

  users.users.aohg.extraGroups = [ "vboxusers" ];

  # 旧 systemd 配置用 virtualisation.virtualbox.host.addNetworkInterface
  # 自动建 vboxnet0（虚拟机 host-only 网络）；框架没有这段。
  # 和旧 unit 一样只调用 hostonlyif create（IP 由 VBox 自己配 192.168.56.1），
  # 接口由 vboxnetadp 异步创建，所以不在这里立刻 ip 命令。
  dinit.services.vboxnet0 = {
    type = "scripted";
    command = pkgs.writeShellScript "vboxnet0" ''
      if [ ! -e /sys/class/net/vboxnet0 ]; then
        ${config.programs.virtualbox.package}/bin/VBoxManage hostonlyif create || true
      fi
      if [ -e /sys/class/net/vboxnet0 ]; then
        ${pkgs.iproute2}/bin/ip link set vboxnet0 up || true
      fi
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
