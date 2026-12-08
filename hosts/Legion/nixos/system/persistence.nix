# Legion 主机：持久化状态。
#
# 必须挺过 tmpfs 根文件系统的系统和 home 路径由共享的
# impermanence 模块（aohg.persistence.*）绑定挂载；其余胶水
# （agenix 身份、稳定的 SSH 主机密钥、nix-ld）在 stage 2 运行。
{
  config,
  lib,
  pkgs,
  agenixSecrets,
  ...
}:
{
  aohg.persistence.system.root = "/persistent";
  aohg.persistence.system.directories = [
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/noctalia-greeter"
    "/var/lib/private/mihomo"
    "/var/lib/AccountsService"
    "/var/lib/bluetooth"
    "/var/lib/upower"
    "/var/lib/power-profiles-daemon"
    "/var/lib/udisks2"
    "/var/lib/colord"
    "/var/lib/fwupd"
    "/var/log"
    "/var/lib/logrotate"
    # sshd 主机密钥：/var 是 tmpfs，不持久化的话每次启动都会换密钥
    "/var/lib/sshd"
  ];

  aohg.persistence.home.root = "/persistent/home/aohg";
  aohg.persistence.home.directories = [
    ".dsh"
    ".config"
    ".local"
    ".ssh"
    ".steam"
    ".aspnet"
    ".cache"
    "Applications"
    "Desktop"
    "Projects"
    "Public"
    "Templates"
    "vm-space"
  ];

  dinit.stage2PreActivation = ''
    mkdir -p /run/agenix
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ]; then
      if ! ${pkgs.age}/bin/age -d -i /persistent/etc/ssh/ssh_host_ed25519_key \
        ${agenixSecrets}/user-password.age > /run/agenix/user-password; then
        cp /persistent/secrets/user-password /run/agenix/user-password
      fi
    else
      cp /persistent/secrets/user-password /run/agenix/user-password
    fi
    chmod 0400 /run/agenix/user-password

    # userborn 从 /var/lib/nixos 读取它的 uid/gid 映射表。这个绑定
    # 必须在 activation 运行前完成，否则 userborn 会从空状态
    # 启动，并在每次启动时重新创建所有系统用户。
    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos
  '';

  dinit.stage2Commands = ''
    home=/home/aohg
    if [ -f /persistent/home/aohg/.gitconfig ] && [ ! -e "$home/.gitconfig" ]; then
      ln -s /persistent/home/aohg/.gitconfig "$home/.gitconfig"
    fi
    # 供 agenix 身份使用的稳定 SSH 主机密钥。
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -e /etc/ssh/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /etc/ssh/ssh_host_ed25519_key
      chmod 0600 /etc/ssh/ssh_host_ed25519_key
    fi
    # noctalia-greeter 从 /var/lib/noctalia-greeter 读取配置
    mkdir -p /lib64
    ln -sfn ${pkgs.nix-ld}/libexec/nix-ld /lib64/ld-linux-x86-64.so.2
  '';
}
