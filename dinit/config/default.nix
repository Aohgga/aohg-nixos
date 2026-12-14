# 本仓库各主机共用的 dinit 模块：相当于
# 原 aohg-nixos 的 `nixos/default.nix`。通用模块来自框架
#（nixos-dinit）；本文件挑选这里每台主机都需要的功能模块。
#
# 主机特定的模块仍留在 hosts/<Host>/config/ 中。
{ modules, ... }:
{
  imports = [
    # 系统
    ./system/boot/loader.nix
    ./system/boot/plymouth.nix
    ./system/boot/confirm.nix
    ./system/core
    ./system/core/packages.nix
    ./system/health
    ./system/locale
    ./system/logging
    ./system/network
    ./system/nix
    ./system/persistence/btrfs-wipe.nix
    ./system/persistence/impermanence.nix
    ./system/security
    ./system/ssh
    ./system/time
    ./system/tools/tools.nix
    ./system/tools/update-notify.nix
    ./system/tools/nrs.nix
    ./system/users
    ./startup/base.nix

    # 系统配置（值）与本地模块（封装）
    ./desktop/display/umbriel.nix
    ./desktop/input/input.nix
    ./desktop/theme/theme.nix
    ../local

    # 框架功能模块
    modules.accounts-daemon
    modules.agenix
    modules.chronyd
    modules.cron
    modules.dconf
    modules.bluetooth
    modules.fish
    modules.gnome-keyring
    modules.plymouth
    modules.greetd
    modules.gvfs
    modules.networkmanager
    modules.mihomo
    modules.smartd
    modules."scx-loader"
    modules.zram-swap
    modules.dinit-health
    modules.getty
    modules.noctalia
    modules.nix-daemon
    modules.openssh
    modules.polkit
    modules.pipewire
    modules.power-profiles-daemon
    modules.rtkit
    modules.upower
    modules.sudo
    modules.udisks2
    modules.umbriel
  ];
}
