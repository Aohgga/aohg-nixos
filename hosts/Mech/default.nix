# Mech 的 NixOS 入口：通用模块 + 本机 nixos/ 下的模块 + home 入口。
{ config, ... }:
{
  imports = [
    ../../nixos/default.nix

    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix

    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/hardware-configuration.nix
    ./nixos/hardware/lact.nix
    ./nixos/hardware/reims-vgpu.nix

    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix
    ./nixos/system/impermanence.nix

    ../../nixos/system/services/flatpak.nix

    # virtualisation.nix（VirtualBox）暂时不启用：unstable 上游 virtualbox-host.nix
    # 和 virtualbox 包的参数不匹配，求值直接报错。上游修好后把这行加回来即可。

    ../../home/default.nix
  ];

  hjem.users.${config.local.primaryUser.name}.imports = [ ./home/default.nix ];

  networking.hostName = "Mech";
  system.stateVersion = "26.11";
}
