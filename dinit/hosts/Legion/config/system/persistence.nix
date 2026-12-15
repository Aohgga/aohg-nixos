# Legion 主机：持久化状态。
#
# 必须挺过 tmpfs 根文件系统的系统和 home 路径由共享的
# impermanence 模块（aohg.persistence.*）绑定挂载；其余胶水
# （agenix 身份、稳定的 SSH 主机密钥）在 stage 2 运行。
{
  config,
  lib,
  pkgs,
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
    "/var/lib/dbus"
  ];

  aohg.persistence.home.root = "/persistent/home/${config.aohg.user.name}";

  dinit.stage2PreActivation = ''
    mkdir -p /run/agenix
    _password_fallback=/persistent/secrets/user-password
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ]; then
      if ! ${pkgs.age}/bin/age -d -i /persistent/etc/ssh/ssh_host_ed25519_key \
        ${config.aohg.secretsPath}/user-password.age > /run/agenix/user-password 2>/run/agenix/user-password.err; then
        cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
      fi
    else
      cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
    fi
    if [ -s /run/agenix/user-password ]; then
      chmod 0400 /run/agenix/user-password
    else
      echo "dinit-stage2: user-password 解密失败，且没有 $_password_fallback" > /dev/console
    fi

    # userborn 从 /var/lib/nixos 读取它的 uid/gid 映射表。这个绑定
    # 必须在 activation 运行前完成，否则 userborn 会从空状态
    # 启动，并在每次启动时重新创建所有系统用户。
    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos
  '';

  dinit.stage2Commands = ''
    home=${config.users.users.${config.aohg.user.name}.home}
    if [ -f ${config.aohg.persistence.home.root}/.gitconfig ] && [ ! -e "$home/.gitconfig" ]; then
      ln -s ${config.aohg.persistence.home.root}/.gitconfig "$home/.gitconfig"
    fi
    # 供 agenix 身份使用的稳定 SSH 主机密钥。
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -e /etc/ssh/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /etc/ssh/ssh_host_ed25519_key
      chmod 0600 /etc/ssh/ssh_host_ed25519_key
    fi
    # dinit 的 openssh 实际读 HostKey=/var/lib/sshd/...，/etc/ssh 那份不够；
    # Mech 的 stage2 已经这样迁移，Legion 也要复制到 /var/lib/sshd。
    mkdir -p /var/lib/sshd
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -s /var/lib/sshd/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /var/lib/sshd/ssh_host_ed25519_key
      cp /persistent/etc/ssh/ssh_host_ed25519_key.pub /var/lib/sshd/ssh_host_ed25519_key.pub 2>/dev/null || true
      chmod 0600 /var/lib/sshd/ssh_host_ed25519_key
    fi
  '';
}
