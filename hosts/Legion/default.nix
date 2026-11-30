# Legion 的 NixOS 入口：通用模块 + 本机 nixos/ 下的模块 + home 入口。
{ config, ... }:
{
  imports = [
    ../../nixos/default.nix

    ./nixos/apps/jellyfin.nix

    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix
    ./nixos/desktop/swayimg.nix

    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/hardware-configuration.nix

    ./nixos/system/boot.nix
    ./nixos/system/impermanence.nix
    ./nixos/system/xdg-dirs.nix

    ../../nixos/apps/game/steam.nix
    ../../nixos/desktop/input/wl-kbptr.nix
    ../../nixos/desktop/input/ydotool.nix

    ../../home/default.nix
  ];

  hjem.users.${config.local.primaryUser.name}.imports = [ ./home/default.nix ];

  networking.hostName = "Legion";
  system.stateVersion = "26.05";
}
