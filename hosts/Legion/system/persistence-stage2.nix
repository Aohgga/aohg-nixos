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
  imports = [ ./persistence.nix ];

  dinit.stage2PreActivation = ''
    # userborn 从 /var/lib/nixos 读取它的 uid/gid 映射表。这个绑定
    # 必须在 activation 运行前完成，否则 userborn 会从空状态
    # 启动，并在每次启动时重新创建所有系统用户。
    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos
  '';

  dinit.stage2Commands = ''
    home=${config.users.users.${config.users.users.aohg.name}.home}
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
