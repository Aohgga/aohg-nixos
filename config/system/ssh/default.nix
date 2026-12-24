# 共享：system/ssh.nix
{ ... }:
{

  services.openssh.settings.PasswordAuthentication = false;
  services.openssh.settings.KbdInteractiveAuthentication = false;
  services.openssh.settings.PermitRootLogin = "no";

  aohg.persistence.system.directories = [
    "/etc/ssh"
    "/var/lib/sshd"
  ];

  # 用 openresolv 代替 systemd-resolved。NetworkManager 里写死了
  # resolvconf 路径，NM 模块一旦启用本项就把 rc-manager 切到
  # "resolvconf"。/etc/resolv.conf 必须指向 /run，因为 /etc 是只读的
  # store 树。
}
