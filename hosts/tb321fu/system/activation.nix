{ config, lib, pkgs, ... }:
{
  # activation 前解密 agenix 的用户密码，与 Mech/Legion 使用同一份密文。
  dinit.stage2PreActivation = lib.optionalString
    (config.aohg.user.passwordFile == "/run/agenix/user-password")
    ''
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
      fi
    '';
}
