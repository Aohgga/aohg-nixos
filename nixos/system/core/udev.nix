# 每个主机都需要的共享 dinit 系统部分：udev 和 nix store 权限。
{ pkgs, ... }:
{
  services.udev.enable = true;

  # store 是来自持久化文件系统的 bind mount；确保在任何东西写入之前
  # 设置好预期的所有者/模式，并清除上一次启动遗留的
  # 过时守护进程 socket。
  dinit.services.nix-store-perms = {
    type = "scripted";
    command = "${pkgs.writeShellScript "nix-store-perms" ''
      ${pkgs.coreutils}/bin/chown -f 0:30000 /nix/store || true
      ${pkgs.coreutils}/bin/chmod -f 1775 /nix/store || true
      ${pkgs.coreutils}/bin/rm -f /nix/var/nix/daemon-socket/socket || true
    ''}";
    depends-on = [ "tmpfiles" ];
    restart = false;
    "log-type" = "buffer";
  };
}
