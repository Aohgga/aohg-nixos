{ config, lib, pkgs, ... }:
{
  imports = [
    ../../../modules/tb321fu/hardware/default.nix
    ../../../modules/tb321fu/hardware/services.nix
    ../../../modules/tb321fu/hardware/audio.nix
    ../../../modules/tb321fu/hardware/reboot.nix
  ];

  aohg.services.hwclock.enable = true;
  hardware.uinput.enable = true;
  aohg.user.extraGroups = [
    config.programs.ydotool.group
    "dialout"
  ];

  services.power-profiles-daemon.enable = lib.mkForce false;
  services.elogind.settings.Login.HandlePowerKey = "ignore";
  services.zram-swap.enable = true;
  services.zram-swap.memoryPercent = 100;
  services.udev.packages = [ pkgs.tb321fu-udev-hide-vendor-partitions ];

  services.scx-loader.enable = true;
  services.scx-loader.defaultSched = "scx_lavd";
  services.tuned.enable = true;
  services.tuned.ppdSupport = true;
  services.tuned.ppdSettings.main.default = "performance";
}
