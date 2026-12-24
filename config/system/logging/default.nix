# 共享：system/logging.nix（syslogd 日志轮转 + cron 任务）
{ config, lib, pkgs, ... }:
let
  user = config.users.users.aohg.name;
  group = config.users.users.${user}.group;
in
{
  services.cron = {
    enable = true;
    systemCronJobs = [
      "0 3 * * 0 root ${pkgs.nix}/bin/nix-collect-garbage --delete-older-than 14d"
      "0 4 * * 0 root ${pkgs.util-linux}/bin/fstrim -av"
      "30 2 * * * root ${pkgs.logrotate}/bin/logrotate /etc/logrotate.conf"
    ];
  };

  environment.etc."logrotate.conf".text = lib.mkForce ''
    include /etc/logrotate.d/dinit
    include /etc/logrotate.d/syslog
  '';

  # sysklogd 写纯文本日志；像 dinit 的日志一样轮转它们。

  environment.etc."logrotate.d/syslog".text = ''
    /var/log/messages /var/log/secure /var/log/cron {
      weekly
      rotate 4
      compress
      delaycompress
      missingok
      notifempty
      copytruncate
    }
  '';

  # dinit 为每个服务在 /var/log/dinit 中写一个日志文件（参见 dinit.logDir）

  environment.etc."logrotate.d/dinit".text = ''
    /var/log/dinit/*.log {
      daily
      rotate 7
      compress
      delaycompress
      missingok
      notifempty
      copytruncate
    }
  '';

  aohg.persistence.system.directories = [
    "/var/lib/logrotate"
    "/var/log"
  ];
  # 用户级 dinit 日志由 dinit.userLogDir 写到 ~/.local/state/dinit。
  aohg.persistence.home.directories = [
    ".local/state/dinit"
  ];

  systemd.tmpfiles.rules = [
    "d /var/log/dinit 0755 root root -"
    "d /var/log/dinit/user 0755 ${user} ${group} -"
    "d /var/lib/logrotate 0755 root root -"
  ];
}
