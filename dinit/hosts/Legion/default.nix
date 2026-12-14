# Legion 主机入口：模块导入与全局 dinit 设置。
#
# 软件包定义位于 packages/；主机特定设置位于 nixos/（system、services、desktop、
# apps）。
# Legion 的 nixos-dinit 配置。
#
# 对应原始 NixOS 配置的 hosts/Legion：
#   - tmpfs 的 / 和 /home，xfs 的 /persistent（按 UUID），/nix 从
#     /persistent/nix 绑定挂载，vfat 的 /boot 和 xfs 的 /data
#   - NetworkManager、openssh、polkit、seatd、greetd、umbriel/noctalia 会话
#   - 没有 LUKS/LVM
#
# 图形登录器是 noctalia-greeter，它会启动 `umbriel`
# 会话；noctalia 作为该会话内的 dinit 用户服务运行。
{ modules, ... }:
{
  imports = [
    ../../nixos/default.nix
    ../../nixos/apps
    ../../nixos/apps/Game/protontricks.nix
    ../../nixos/apps/Game/steam.nix
    ./nixos/apps/jellyfin.nix
    ./nixos/apps/glide-browser.nix
    ./nixos/apps/zen-browser.nix
    ./nixos/apps/mouselook.nix
    modules.ydotool
    ./nixos/desktop/fonts.nix
    ./nixos/desktop/cursors.nix
    ./nixos/desktop/mouselook.nix
    ./packages
    ./nixos/desktop/umbriel-overrides.nix
    ./nixos/desktop/kitty-fonts.nix
    ./nixos/desktop/swayimg.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/power.nix
    ./nixos/hardware/udev.nix
    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix
    ./nixos/system/xdg-dirs.nix
    ./nixos/system/persistence.nix
    ./nixos/services/jellyfin.nix
    ./nixos/desktop/greeter.nix
  ];


  networking.hostName = "Legion";

  programs.ydotool.enable = true;

  dinit.enable = true;
  dinit.logDir = "/var/log/dinit";
  dinit.userLogDir = "$HOME/.local/state/dinit";
  dinit.failOnLegacyServices = true;
}
