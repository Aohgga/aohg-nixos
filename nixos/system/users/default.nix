# Legion 主机：system/users.nix
{
  lib,
  pkgs,
  ...
}:
{
  users.users.aohg = {
    isNormalUser = true;
    # rootless podman/docker 需要 /etc/subuid + /etc/subgid；userborn
    # 会在 >=100000 处分配稳定的 65536 宽区间。
    autoSubIdRange = true;
    # agenix 不属于 dinit 框架；从正在运行的 NixOS 里复制一次解密后的
    # 密码哈希：
    #   sudo mkdir -p /persistent/secrets
    #   sudo cp /run/agenix/user-password /persistent/secrets/user-password
    #   sudo chmod 600 /persistent/secrets/user-password
    passwordFile = "/run/agenix/user-password";
    uid = 1000;
    home = "/home/aohg";
    shell = "${pkgs.fish}/bin/fish";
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

  users.users.chrony = {
    isSystemUser = true;
    group = "chrony";
    home = "/var/lib/chrony";
    description = "chrony 守护进程用户";
  };

  users.groups.chrony = { };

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
}
