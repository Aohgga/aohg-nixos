{ config, pkgs, ... }:
{
  # activation 里的 userborn 会读 /var/lib/nixos 的 uid/gid 映射和
  # /run/agenix/user-password，两者必须在 activation 之前就绪。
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

    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos

    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -s /var/lib/sshd/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /var/lib/sshd/ssh_host_ed25519_key
      cp /persistent/etc/ssh/ssh_host_ed25519_key.pub /var/lib/sshd/ssh_host_ed25519_key.pub 2>/dev/null || true
      chmod 0600 /var/lib/sshd/ssh_host_ed25519_key
    fi
  '';
}
