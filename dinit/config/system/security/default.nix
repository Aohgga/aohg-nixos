# 共享：system/security.nix
{
  config,
  lib,
  pkgs,
  noctaliaGreeterPkg,
  ...
}:
{
  services.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id.indexOf("org.freedesktop.NetworkManager.") === 0 &&
          subject.isInGroup("networkmanager")) {
        return polkit.Result.YES;
      }
      if (action.id.indexOf("org.freedesktop.udisks2.") === 0 &&
          subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
      if (action.id.indexOf("org.freedesktop.login1.") === 0 &&
          subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
      // 原 passwordless-sync-users：主用户可在欢迎界面无密码同步外观。
      if (action.id == "org.noctalia.greeter.sync-appearance" &&
          action.lookup("program") == "${noctaliaGreeterPkg}/bin/noctalia-greeter-apply-appearance" &&
          action.lookup("user") == "root" &&
          subject.local && subject.active && subject.user == "${config.aohg.user.name}") {
        return polkit.Result.YES;
      }
    });
  '';


  services.agenix = {
    identityFile = "/persistent/etc/ssh/ssh_host_ed25519_key";
    secrets = {
      github-token = {
        source = config.aohg.secretsPath + "/github-token.age";
        owner = "${config.aohg.user.name}:${config.users.users.${config.aohg.user.name}.group}";
      };
      musicfox-cookie = {
        source = config.aohg.secretsPath + "/musicfox-cookie.age";
        owner = "${config.aohg.user.name}:${config.users.users.${config.aohg.user.name}.group}";
      };
      mihomo-config = {
        source = config.aohg.secretsPath + "/mihomo-config.age";
        owner = "root:root";
      };
    };
  };

  # gcr-ssh-agent 的 socket；导出到每个 PAM 会话（login、greetd、
  # sshd、su），终端和 git 都能取到。

  security.pam.environment.SSH_AUTH_SOCK.default = "/run/user/${toString config.aohg.user.uid}/gcr/ssh";

  # 用 PAM 密码解锁登录 keyring（与 NixOS 相同）。

  security.pam.services.login.text = lib.mkAfter ''
    session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
  '';

  security.pam.services.greetd.text = lib.mkForce ''
    account required pam_unix.so
    # 下面的 pam_unix 是 "sufficient"，成功后会终止栈。
    # pam_gnome_keyring 需要 PAM_AUTHTOK，所以先跑一个 optional 的副本，
    # 让 sufficient 那条复用已缓存的 token。
    auth optional pam_unix.so likeauth nullok
    auth optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so use_authtok
    auth sufficient pam_unix.so likeauth nullok try_first_pass
    auth required pam_deny.so
    password sufficient pam_unix.so nullok yescrypt
    session required pam_env.so conffile=/etc/security/pam_env.conf readenv=0
    session required pam_unix.so
    session required pam_loginuid.so
    session required pam_limits.so
    session optional ${pkgs.elogind}/lib/security/pam_elogind.so
    session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
    session optional ${pkgs.turnstile}/lib/security/pam_turnstile.so
    # 必须放在 pam_turnstile 之后：把用户管理器挂进本会话的
    # cgroup，好让 logind/polkit 能看到它
    session optional ${pkgs.pam}/lib/security/pam_exec.so type=open_session quiet_log ${config.dinit.sessionCgroupHook}
  '';

  security.pam.services.su.text = lib.mkAfter ''
    auth optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so
    session optional ${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so auto_start
  '';

  # sound-theme-freedesktop + /share/sounds 链接；noctalia 会播放
  # freedesktop 事件音，主题缺失时会报错。
  aohg.persistence.home.directories = [
    ".local/share/keyrings"
    {
      directory = ".ssh";
      mode = "0700";
    }
  ];
  aohg.persistence.system.directories = [ "/etc/ssh" ];
}
