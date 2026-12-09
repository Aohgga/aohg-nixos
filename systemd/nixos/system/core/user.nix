{ config, lib, pkgs, ... }:
let
  cfg = config.aohg.primaryUser;
in
{
  config = {
    age.secrets."user-password" = {
      file = ../../../secrets/user-password.age;
    };

    programs.fish.enable = true;

    users = {
      mutableUsers = false;
      users.${cfg.name} = {
        isNormalUser = true;
        uid = cfg.uid;
        packages = config.aohg.packages;
        hashedPasswordFile = config.age.secrets."user-password".path;
        shell = pkgs.fish;
        autoSubUidGidRange = true;
      };
    };
    services.userborn.enable = true;

    aohg.persistence.home.directories =
      [
        "Applications"
        "Desktop"
        "Projects"
        "Public"
        "Templates"
      ]
      ++ lib.optionals (config.networking.hostName == "Mech") [
        "Archive"
        "Documents"
        "Downloads"
        "Games"
        "Music"
        "Pictures"
        "Videos"
        "VMs"
      ];

    aohg.persistence.system.directories = [ "/var/lib/AccountsService" ];
  };
}
