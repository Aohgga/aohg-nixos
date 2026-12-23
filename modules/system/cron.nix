# 通用 cron 接口：共享配置只声明任务，由 dinit 的 cron 服务执行。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.cron;
in
{
  options.aohg.cron.jobs = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "系统 cron 任务行。";
  };

  config =
    lib.mkIf (cfg.jobs != [ ]) {
      services.cron.enable = true;
      services.cron.systab = cfg.jobs;
    };
}
