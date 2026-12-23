# Legion 主机入口（dinit）：共享模块 + 主机模块 + home。
{
  modules,
  ...
}:
{
  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  aohg.services.hwclock.enable = true;
  programs.plymouth.enable = true;
  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;
  programs.ydotool.dinit-health.enable = true;

  imports = [
    ../../modules/default.nix
    ../../modules/services/dsh.nix
    ../../config/apps
    ../../config/apps/Game/protontricks.nix
    ../../config/apps/Game/steam.nix
    ../../config/apps/Network/glide-browser.nix
    ../../config/apps/Network/zen-browser.nix
    ../../config/desktop/cursors.nix
    ./desktop/fonts.nix
    ../../config/desktop/kitty-fonts.nix
    ../../config/desktop/mouselook.nix
    ./desktop/umbriel
    ./hardware/audio.nix
    ./hardware/bluetooth.nix
    ./hardware/power.nix
    ./hardware/udev.nix
    ./hardware/boot-hardware.nix
    ./hardware/graphics.nix
    ./system/persistence-stage2.nix
    ./desktop/greeter.nix
    ./system/boot.nix
    ./system/filesystem.nix
    ./system/xdg-dirs.nix
    ./system/jellyfin.nix
    ../../config/desktop/ydotool.nix
  ];

  networking.hostName = "Legion";
}
