{ config, lib, pkgs, ... }:
{
  imports = [
    ../../../modules/tb321fu/hardware/default.nix
    ../../../modules/tb321fu/hardware/services.nix
    ../../../modules/tb321fu/hardware/audio.nix
    ../../../modules/tb321fu/hardware/reboot.nix
  ];

  aohg.services.hwclock.enable = true;
  aohg.user.extraGroups = [
    "dialout"
  ];

  services.power-profiles-daemon.enable = lib.mkForce false;
  services.logind.settings.Login.HandlePowerKey = "ignore";
  # elogind 255.27 的 sleep helper 默认 SuspendMode=deep s2idle，会在挂起前把
  # /sys/power/mem_sleep 写回 deep；TB321FU 在该模式下会被自动唤醒，固定到 s2idle。
  boot.kernelParams = [ "mem_sleep_default=s2idle" ];
  environment.etc."elogind/sleep.conf.d/90-s2idle.conf".text = ''
    [Sleep]
    SuspendMode=s2idle
  '';
  zramSwap.enable = true;
  zramSwap.memoryPercent = 100;
  services.udev.packages = [ pkgs.tb321fu-udev-hide-vendor-partitions ];

  services.scx-loader.enable = true;
  services.scx-loader.config.default_sched = "scx_lavd";
  services.tuned.enable = true;
  services.tuned.ppdSupport = true;
  services.tuned.ppdSettings.main.default = "performance";
  services.tuned.persistState = true;
}
