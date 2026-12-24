# 共享：system/users.nix
{
  config,
  lib,
  pkgs,
  ...
}:
{
  aohg.home.enable = true;

  users.users.aohg = {
    isNormalUser = true;
    autoSubUidGidRange = true;
    uid = 1000;
    home = "/home/aohg";
    hashedPasswordFile = "/run/agenix/user-password";
    shell = pkgs.fish;
    description = "aohg";
    extraGroups = [
      "wheel"
      "video"
      "render"
      "input"
      "audio"
      "networkmanager"
      "seat"
    ];
  };

  users.users.root.shell = lib.mkForce "/bin/sh";

  users.groups.clock = { };

  users.users.greeter.home = lib.mkForce "/var/lib/greetd";

  users.users.greeter.isSystemUser = true;
  users.users.greeter.group = "greeter";
  users.users.greeter.createHome = true;

  users.users.greeter.extraGroups = [
    "video"
    "render"
    "input"
  ];

  users.groups.greeter = { };

  services.greetd.settings.terminal = {
    vt = 1;
    switch = true;
  };

  services.displayManager.noctalia-greeter = {
    settings = {
      session.default = "umbriel";
      user.default = "aohg";
    };
  };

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

  aohg.persistence.system.directories = [
    "/var/lib/bluetooth"
    "/var/lib/noctalia-greeter"
    "/var/lib/power-profiles-daemon"
    "/var/lib/systemd/backlight"
    "/var/lib/upower"
  ];
}
