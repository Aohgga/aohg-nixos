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
