# 共享：system/users.nix
{
  config,
  lib,
  pkgs,
  ...
}:
{
  aohg.home.enable = true;

  users.users.root.shell = lib.mkForce "/bin/sh";

  users.groups.clock = { };

  users.users.greeter.home = lib.mkForce "/var/lib/greetd";

  users.users.greeter.createHome = true;

  users.users.greeter.extraGroups = [
    "video"
    "render"
    "input"
  ];

  # noctalia-greeter 会读这个；它启动的会话是 umbriel，
  # 其 desktop entry 指向 start-umbriel。
  aohg.persistence.home.directories = [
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
  ]
  ++ lib.optionals (config.networking.hostName == "tb321fu") [
    "Documents"
    "Downloads"
    "Music"
    "Pictures"
    "Videos"
    ".config"
    ".local/share"
    ".local/state"
  ];
}
