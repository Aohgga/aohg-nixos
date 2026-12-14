# Flatpak CLI + 桌面集成（aohg-nixos 使用的声明式 nix-flatpak 模块
# 在这里不可用；软件源用 flatpak 自身添加一次，
# 并保存在持久化的 /var/lib/flatpak 中）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.flatpak ];
}
