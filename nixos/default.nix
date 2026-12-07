# 本仓库各主机共用的 dinit 模块：相当于
# aohg-nixos 的 `nixos/default.nix`。通用模块来自框架
#（nixos-dinit）；本文件挑选这里每台主机都需要的功能模块。
#
# 主机特定的模块仍留在 hosts/<Host>/nixos/ 中。
{ modules, ... }:
{
  imports = [
    # 系统
    ./system/audio
    ./system/bluetooth
    ./system/boot/kernel.nix
    ./system/boot/plymouth.nix
    ./system/core
    ./system/core/packages.nix
    ./system/core/udev.nix
    ./system/health
    ./system/locale
    ./system/logging
    ./system/network
    ./system/nix
    ./system/persistence/btrfs-wipe.nix
    ./system/persistence/impermanence.nix
    ./system/power
    ./system/security
    ./system/ssh
    ./system/time
    ./system/tools/tools.nix
    ./system/tools/nrs.nix
    ./system/users

    # 桌面
    ./desktop/display/umbriel.nix
    ./desktop/input/input.nix
    ./desktop/session
    ./desktop/theme/theme.nix

    # home 连接（hjem 模块本身位于 nixos/home/）
    ./home.nix

    # 框架功能模块
    modules.accounts-daemon
    modules.dconf
    modules.bluetooth
    modules.fish
    modules.gnome-keyring
    modules.plymouth
    modules.greetd
    modules.gvfs
    modules.networkmanager
    modules.getty
    modules.nix-daemon
    modules.openssh
    modules.polkit
    modules.pipewire
    modules.power-profiles-daemon
    modules.rtkit
    modules.upower
    modules.sudo
    modules.udisks2
  ];
}
