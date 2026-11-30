{ inputs, config, lib, ... }:
{
  imports = [ inputs.noctalia-greeter.nixosModules.default ];

  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordless-sync-users = [ config.local.primaryUser.name ];
    settings = {
      session.default = "umbriel";
      user.default = config.local.primaryUser.name;
    };
  };

  services.greetd.restart = lib.mkForce true;
  # greetd 可能在 GPU 就绪前失败；默认 5 次/10 秒的 start-limit 会在 1 秒内
  # 用完，之后 systemd 不再重试，只能手动重启。改为无限重试、间隔 1 秒。
  systemd.services.greetd = {
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig.RestartSec = 1;
  };
}
