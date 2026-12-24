# 共享安全策略：polkit 规则、agenix secret 声明、PAM 环境、密钥环持久化。
{ config, lib, pkgs, ... }:
let
  user = config.users.users.aohg.name;
in
{
  security.polkit.enable = true;
  security.polkit.enablePkexecWrapper = true;
  security.rtkit.enable = true;
  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = true;

  age.enable = true;
  age.identityPaths = [ "/persistent/etc/age/identity" ];

  security.polkit.extraConfig = ''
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
    });
  '';

  services.displayManager.noctalia-greeter.passwordlessSyncUsers = [ user ];

  age.secrets = {
    github-token = {
      file = config.aohg.secretsPath + "/github-token.age";
      owner = user;
    };
    musicfox-cookie = {
      file = config.aohg.secretsPath + "/musicfox-cookie.age";
      owner = user;
    };
    mihomo-config = {
      file = config.aohg.secretsPath + "/mihomo-config.age";
      owner = "root";
      group = "root";
    };
    user-password = {
      file = config.aohg.secretsPath + "/user-password.age";
      owner = "root";
      group = "root";
    };
  };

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
}
