# dinit 的 PAM 会话栈。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  keyringEnabled =
    (config.services ? gnome)
    && (config.services.gnome ? gnome-keyring)
    && (config.services.gnome.gnome-keyring.enable or false);
in
{
  config = {

    # 用 PAM 密码解锁登录 keyring（与 NixOS 相同）。

    security.pam.services.login.text = lib.mkAfter (
      lib.optionalString keyringEnabled ''
        session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
      ''
    );

    security.pam.services.greetd.text = lib.mkForce ''
      account required pam_unix.so
      # 下面的 pam_unix 是 "sufficient"，成功后会终止栈。
      # pam_gnome_keyring 需要 PAM_AUTHTOK，所以先跑一个 optional 的副本，
      # 让 sufficient 那条复用已缓存的 token。
      auth optional pam_unix.so likeauth nullok
      ${lib.optionalString keyringEnabled ''
        auth optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so use_authtok
      ''}
      auth sufficient pam_unix.so likeauth nullok try_first_pass
      auth required pam_deny.so
      password sufficient pam_unix.so nullok yescrypt
      session required pam_env.so conffile=/etc/security/pam_env.conf readenv=0
      session required pam_unix.so
      session required pam_loginuid.so
      session required pam_limits.so
      session optional ${pkgs.elogind}/lib/security/pam_elogind.so
      ${lib.optionalString keyringEnabled ''
        session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
      ''}
      session optional ${pkgs.turnstile}/lib/security/pam_turnstile.so
      # 必须放在 pam_turnstile 之后：把用户管理器挂进本会话的
      # cgroup，好让 logind/polkit 能看到它
      session optional ${pkgs.pam}/lib/security/pam_exec.so type=open_session quiet_log ${config.dinit.sessionCgroupHook}
    '';

    security.pam.services.su.text = lib.mkAfter (
      lib.optionalString keyringEnabled ''
        auth optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so
        session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
      ''
    );

  };
}
