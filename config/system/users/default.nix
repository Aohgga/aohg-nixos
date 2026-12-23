# 共享：system/users.nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = config.aohg.user.name;
  group = config.users.users.${user}.group;
in
{
  aohg.home.enable = true;

  users.users.root.shell = lib.mkForce "/bin/sh";

  users.groups.clock = { };

  users.users.greeter.home = lib.mkForce "/var/lib/greetd";

  users.users.greeter.createHome = true;

  aohg.tmpfiles.rules = [
    "d /var/lib/noctalia-greeter 0755 greeter greeter"
    "d /var/lib/bluetooth 0755 root root -"
    "d /var/lib/udisks2 0755 root root -"
    "d /var/lib/power-profiles-daemon 0755 root root -"
    "d /var/lib/upower 0755 root root -"
    "d /var/lib/private/mihomo 0700 root root -"
    # cronie 的 spool 是 /var/spool/cron（不是 Debian 的 /crontabs），
    # 旧规则留下的 /var/spool/cron/crontabs 会被 cron 当成一个不存在的
    # 用户，每分钟刷 "ORPHAN (no passwd entry)"。
    "r /var/spool/cron/crontabs"
    "d /var/log/dinit 0755 root root -"
    "d /var/log/dinit/user 0755 ${user} ${group} -"
    "d /var/lib/logrotate 0755 root root -"
    "d /run/ydotoold 0755 ${user} ${group} -"
    "d /run/resolvconf 0755 root root -"
    "d /dev/net 0755 root root -"
    "c /dev/net/tun 0666 root root - 10:200"
  ];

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
  aohg.persistence.system.directories = [ "/var/lib/AccountsService" ];
}
