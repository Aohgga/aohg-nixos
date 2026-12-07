# Legion 主机：system/logging.nix
{
  config,
  pkgs,
  healthCheck,
  ...
}:
{
  environment.etc."crontab".text = ''
    SHELL=/bin/sh
    PATH=/run/current-system/sw/bin
    0 3 * * 0 root ${pkgs.nix}/bin/nix-collect-garbage --delete-older-than 14d
    0 4 * * 0 root ${pkgs.util-linux}/bin/fstrim -av
    30 2 * * * root ${pkgs.logrotate}/bin/logrotate /etc/logrotate.conf
  '';

  environment.etc."logrotate.conf".text = ''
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

  dinit.services.crond = {
    type = "process";
    command = "${pkgs.cronie}/bin/crond -n";
    depends-on = [ "tmpfiles" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.dinit-health = {
    type = "scripted";
    command = "${healthCheck}";
    depends-on = [ "local-fs" ];
    restart = false;
    "log-type" = "buffer";
  };

  # hjem 会根据当前 manifest 重写 ~/.config/umbriel/config.toml。因此
  # 当前会话使用的配置始终是 Legion 的。
  # 相同的默认策略（丢弃输入，允许 loopback/established/SSH/DHCP）。

  environment.systemPackages = [ pkgs.cronie ];
}
