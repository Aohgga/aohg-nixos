# Legion 的 NixOS 入口：通用模块 + 本机 nixos/ 下的模块 + home 入口。
{ config, ... }:
{
  imports = [
    ../../nixos/default.nix

    # 本机专属
    ./nixos/apps/jellyfin.nix
    ./nixos/apps/Network/glide-browser.nix
    ./nixos/apps/Network/zen-browser.nix
    ./nixos/apps/Utility/mouselook.nix

    ./nixos/desktop/cursors.nix
    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix
    ./nixos/desktop/swayimg.nix

    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/graphics.nix

    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix
    ./nixos/system/xdg-dirs.nix

    # 本机启用的通用模块
    ../../nixos/apps/Game/steam.nix
    ../../nixos/desktop/input/wl-kbptr.nix
    ../../nixos/desktop/input/ydotool.nix

    ../../home/default.nix
  ];

  hjem.users.${config.aohg.primaryUser.name}.imports = [ ./home/default.nix ];

  networking.hostName = "Legion";
  system.stateVersion = "26.05";
  nixpkgs.hostPlatform = "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = config.hardware.enableRedistributableFirmware;
}
