# Mech 主机入口（dinit）：共享模块 + 主机模块 + home。
#
# 移植自 aohg-nixos 的 hosts/Mech：btrfs-wipe、impermanence 列表、lact、
# virtualbox 以及主机特定的 hardware/desktop/apps 模块。
{
  config,
  lib,
  modules,
  ...
}:
{
  imports = [
    ../../nixos/default.nix
    ../../nixos/apps
    ./nixos/apps/helium.nix
    ./nixos/apps/splayer-next.nix
    ./nixos/apps/jellyfin-mpv-shim.nix
    ./nixos/apps/reims-ctl.nix
    ../../nixos/apps/System/virtualbox.nix
    modules.lact
    modules.virtualbox

    ./packages
    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/lact.nix
    ./nixos/hardware/virtualbox.nix
    ./nixos/hardware/reims-vgpu.nix
    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix
    ./nixos/home.nix
  ];

  networking.hostName = "Mech";

  dinit.enable = true;
  dinit.logDir = "/var/log/dinit";
  dinit.userLogDir = "$HOME/.local/state/dinit";

  # 在 btrfs-wipe 之后保留（与 aohg-nixos 的 hosts/Mech 相同的列表）。
  aohg.persistence.system.directories = [
    "/var/lib/bluetooth"
    "/etc/lact"
    "/var/lib/noctalia-greeter"
    "/var/lib/flatpak"
    # sshd 主机密钥（/var 每次启动重置）
    "/var/lib/sshd"
  ];
  aohg.persistence.home.directories = [
    ".config/SPlayer-Next"
    ".config/jellyfin-mpv-shim"
    ".config/net.imput.helium"
    ".config/VirtualBox"
    ".config/lact"
    ".config/reims-ctl"
    ".local/share/reims-ctl"
    ".cargo"
    ".rustup"
    ".local/share/flatpak"
    ".var/app"
  ];
}
