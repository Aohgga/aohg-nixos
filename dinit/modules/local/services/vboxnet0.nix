# VirtualBox host-only 网络接口。
#
# 只调用 hostonlyif create（IP 由 VBox 自己配 192.168.56.1），接口由
# vboxnetadp 异步创建，所以这里等它出现再 up；等不到就让服务失败，而不是
# “成功但接口不存在”。接口名的 udev 规则属于硬件层，写在主机模块里。
{ config, lib, pkgs, ... }:
let
  inherit (lib)
    literalExpression
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.aohg.services.vboxnet0;
in
{
  options.aohg.services.vboxnet0 = {
    enable = mkEnableOption "VirtualBox host-only 接口";

    package = mkOption {
      type = types.package;
      default = config.programs.virtualbox.package;
      defaultText = literalExpression "config.programs.virtualbox.package";
      description = "提供 `VBoxManage` 的 VirtualBox 包。";
    };

    interface = mkOption {
      type = types.str;
      default = "vboxnet0";
      description = "host-only 接口名。";
    };
  };

  config = mkIf cfg.enable {
    dinit.services.vboxnet0 = {
      type = "scripted";
      command = pkgs.writeShellScript "vboxnet0" ''
        if [ ! -e /sys/class/net/${cfg.interface} ]; then
          ${cfg.package}/bin/VBoxManage hostonlyif create || true
        fi
        i=0
        while [ ! -e /sys/class/net/${cfg.interface} ] && [ "$i" -lt 60 ]; do
          i=$((i + 1))
          ${pkgs.coreutils}/bin/sleep 0.5
        done
        ${pkgs.iproute2}/bin/ip link set ${cfg.interface} up 2>/dev/null || true
        ${pkgs.iproute2}/bin/ip link show ${cfg.interface} >/dev/null 2>&1
      '';
      depends-on = [
        "rcboot"
        "udev-settle"
      ];
      restart = false;
    };
  };
}
