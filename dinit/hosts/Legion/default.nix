# Legion 主机入口：模块导入与全局 dinit 设置。
#
# 软件包定义位于 packages/；主机特定设置位于 config/（system、services、desktop、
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
    ../../config/default.nix
    ../../config/startup/legion.nix
    ../../config/apps
    ../../config/apps/Game/protontricks.nix
    ../../config/apps/Game/steam.nix
    ./config/apps/glide-browser.nix
    ./config/apps/zen-browser.nix
    modules.ydotool
    ./config/desktop/fonts.nix
    ./config/desktop/cursors.nix
    ./config/desktop/mouselook.nix
    ./packages
    ./config/desktop/umbriel
    ./config/desktop/kitty-fonts.nix
    ./config/desktop/swayimg.nix
    ./config/hardware/graphics.nix
    ./config/hardware/audio.nix
    ./config/hardware/bluetooth.nix
    ./config/hardware/power.nix
    ./config/hardware/udev.nix
    ./config/system/boot.nix
    ./config/system/filesystem.nix
    ./config/system/xdg-dirs.nix
    ./config/system/persistence.nix
    ./config/services/jellyfin.nix
    ./config/desktop/greeter.nix
  ];

  networking.hostName = "Legion";
}
