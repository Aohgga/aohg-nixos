# Mech 的 NixOS 入口：通用模块 + 本机 nixos/ 下的模块 + home 入口。
{ config, ... }:
{
  imports = [
    ../../nixos/default.nix

    # 本机专属
    ./nixos/apps/AudioVideo/jellyfin-mpv-shim.nix
    ./nixos/apps/AudioVideo/splayer-next.nix
    ./nixos/apps/Network/helium.nix
    ./nixos/apps/System/reims-ctl.nix

    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix

    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/lact.nix
    ./nixos/hardware/reims-vgpu.nix

    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix

    # 本机启用的通用模块
    ../../nixos/apps/System/virtualbox.nix
    ../../nixos/system/services/flatpak.nix

    ../../home/default.nix
  ];

  hjem.users.${config.aohg.primaryUser.name}.imports = [ ./home/default.nix ];

  networking.hostName = "Mech";
  system.stateVersion = "26.11";
  nixpkgs.hostPlatform = "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = config.hardware.enableRedistributableFirmware;
}
