# 共享安全策略：polkit 规则、agenix secret 声明、PAM 环境、密钥环持久化。
{ config, lib, pkgs, ... }:
let
  user = config.aohg.user.name;
  group = config.users.users.${user}.group;
in
{
  aohg.polkit.enable = true;
  aohg.security.rtkit.enable = true;
  aohg.security.gnome-keyring.enable = true;

  services.agenix.enable = true;

  aohg.polkit.extraConfig = ''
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
      // passwordless-sync-users：主用户可在欢迎界面无密码同步外观。
      if (action.id == "org.noctalia.greeter.sync-appearance" &&
          action.lookup("program") == "${config.aohg.greeter.package}/bin/noctalia-greeter-apply-appearance" &&
          action.lookup("user") == "root" &&
          subject.local && subject.active && subject.user == "${user}") {
        return polkit.Result.YES;
      }
    });
  '';

  services.agenix.secrets = {
    github-token = {
      source = config.aohg.secretsPath + "/github-token.age";
      owner = "${user}:${group}";
    };
    musicfox-cookie = {
      source = config.aohg.secretsPath + "/musicfox-cookie.age";
      owner = "${user}:${group}";
    };
    mihomo-config = {
      source = config.aohg.secretsPath + "/mihomo-config.age";
      owner = "root:root";
    };
  };

  aohg.pam.environment.SSH_AUTH_SOCK.default = "/run/user/${toString config.aohg.user.uid}/gcr/ssh";

  aohg.persistence.home.directories = [
    ".local/share/keyrings"
    {
      directory = ".ssh";
      mode = "0700";
    }
    {
      directory = ".gnupg";
      mode = "0700";
    }
  ];
  aohg.persistence.system.directories = [ "/etc/ssh" ];
}
