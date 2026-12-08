# Legion 主机：system/users.nix
{
  lib,
  pkgs,
  ...
}:
{

  users.users.root.shell = lib.mkForce "/bin/sh";

  users.groups.clock = { };

  users.users.greeter.home = lib.mkForce "/var/lib/greetd";

  users.users.greeter.createHome = true;

  # impermanence 会给每个 bind mount 目标再追加一条 `d ... root root`
  # 规则，位置在这段之后，会把 greetd/noctalia-greeter 需要的属主改回
  # root:root（noctalia-greeter 就是因为目录不可写才存不了 sync.toml）。
  # 用最后的 `z` 规则把属主改回来。
  dinit.tmpfiles.rules = lib.mkMerge [
    [
      "d /var/lib/greetd 0755 greeter greeter"
      "d /var/lib/noctalia-greeter 0755 greeter greeter"
      "d /var/lib/bluetooth 0755 root root -"
      "d /var/lib/udisks2 0755 root root -"
      "d /var/lib/power-profiles-daemon 0755 root root -"
      "d /var/lib/upower 0755 root root -"
      "d /var/lib/private/mihomo 0700 root root -"
      "d /var/lib/chrony 0750 chrony chrony -"
      # cronie 的 spool 是 /var/spool/cron（不是 Debian 的 /crontabs），
      # 旧规则留下的 /var/spool/cron/crontabs 会被 cron 当成一个不存在的
      # 用户，每分钟刷 "ORPHAN (no passwd entry)"。
      "d /var/spool/cron 0755 root root -"
      "d /etc/cron.d 0755 root root -"
      "r /var/spool/cron/crontabs"
      "d /var/log 0755 - - -"
      "d /var/log/dinit 0755 root root -"
      "d /var/log/dinit/user 0755 aohg users -"
      # 用户 dinit 实例的服务日志目录和依赖目录。必须在用户登录前存在：
      # 否则 dinit 打开第一个服务日志（dbus-setenv 等）失败，用户实例
      # 一连串服务跟着 FAILED（gen16 登录黑屏的根因）。
      "d /home/aohg/.local/state/dinit 0755 aohg users -"
      "d /home/aohg/.config/dinit.d 0755 aohg users -"
      "d /var/lib/logrotate 0755 root root -"
      "d /run/ydotoold 0755 aohg users -"
      "d /run/resolvconf 0755 root root -"
      "d /dev/net 0755 root root -"
      "c /dev/net/tun 0666 root root - 10:200"
    ]
    (lib.mkAfter [
      # 覆盖 impermanence 追加的 root:root（/var/lib/greetd 不在持久化
      # 列表里，greetd 模块自己把它设成 0700，不要动）
      "z /var/lib/noctalia-greeter 0755 greeter greeter -"
    ])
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
  ];
  aohg.persistence.system.directories = [ "/var/lib/AccountsService" ];
}
