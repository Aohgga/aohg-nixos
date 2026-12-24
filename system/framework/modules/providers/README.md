# Providers

`providers.` 命名空间用于把高层的软件概念与具体的后端实现分开。

- `providers.scheduler`：调度器抽象，例如 `cron`（`fcron`、`mcron`、`jobber`、`systemd.timers` 等）：

```
  providers.scheduler.tasks = {
    logrotate = {
      interval = "hourly";
      command = "${cfg.package}/bin/logrotate ${configFile}";
    };
  };
```

- `providers.privileges`：权限提升实现抽象，例如 `sudo`（`sudo-rs`、`doas`、`please` 等）：

```
  providers.privileges.rules = [
    { command = "/run/current-system/sw/bin/reboot";
      groups = [ "automation" ];
    }
  ];
```
