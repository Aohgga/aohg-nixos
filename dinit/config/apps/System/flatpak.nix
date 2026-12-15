# Flatpak CLI + 桌面集成（aohg-nixos 使用的声明式 nix-flatpak 模块
# 在这里不可用；软件源用 flatpak 自身添加一次，
# 并保存在持久化的 /var/lib/flatpak 中）。
{ config, lib, pkgs, ... }:
{
  environment.systemPackages = [ pkgs.flatpak ];

  # 对应 systemd 版 nix-flatpak 的 declarative remotes/overrides。启动时
  # 幂等补一次；离线时失败不阻塞启动。
  dinit.tasks = lib.mkIf (config.services ? flatpak && config.services.flatpak.enable) {
    flatpak-remotes = {
      command = "${pkgs.writeShellScript "flatpak-remotes" ''
        set -u
        ${pkgs.flatpak}/bin/flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
        ${pkgs.flatpak}/bin/flatpak remote-add --system --if-not-exists flatpark https://dl.flatpark.org/flatpark.flatpakrepo || true
        ${pkgs.flatpak}/bin/flatpak override --system --filesystem=/nix/store:ro || true
        ${pkgs.flatpak}/bin/flatpak override --system --filesystem=xdg-config/gtk-3.0:ro || true
        ${pkgs.flatpak}/bin/flatpak override --system --filesystem=xdg-config/gtk-4.0:ro || true
        ${pkgs.flatpak}/bin/flatpak override --system --filesystem=xdg-data/themes:ro || true
        ${pkgs.flatpak}/bin/flatpak override --system --env=GTK_THEME=adw-gtk3 || true
      ''}";
      depends-on = [ "local-fs" "dbusd" "polkitd" ];
      "log-type" = "buffer";
    };
  };
}
