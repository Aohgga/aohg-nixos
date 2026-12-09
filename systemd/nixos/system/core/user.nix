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

    # XDG 用户目录映射：Legion 的 Documents/Downloads/Games/Music/Pictures/Videos
    # 指向 /data（见 hosts/Legion/nixos/system/xdg-dirs.nix），其余目录和 Mech
    # 一样走持久化，两种情况下这份映射都成立。
    hjem.users.${cfg.name}.xdg.config.files."user-dirs.dirs".text = ''
      XDG_DESKTOP_DIR="$HOME/Desktop"
      XDG_DOCUMENTS_DIR="$HOME/Documents"
      XDG_DOWNLOAD_DIR="$HOME/Downloads"
      XDG_MUSIC_DIR="$HOME/Music"
      XDG_PICTURES_DIR="$HOME/Pictures"
      XDG_PROJECTS_DIR="$HOME/Projects"
      XDG_PUBLICSHARE_DIR="$HOME/Public"
      XDG_TEMPLATES_DIR="$HOME/Templates"
      XDG_VIDEOS_DIR="$HOME/Videos"
    '';
  };
}
