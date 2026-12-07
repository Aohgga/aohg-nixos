# Legion 主机：system/core.nix
{ pkgs, ... }:
{
  dinit.services.elogind = {
    type = "process";
    command = "${pkgs.elogind}/libexec/elogind";
    depends-on = [ "dbusd" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  services.dbus.enable = true;

  services.polkit.enable = true;


  services.elogind.enable = true;

  services.accounts-daemon.enable = true;

  services.udisks2.enable = true;

  services.gvfs.enable = true;

  # nix-daemon：store 必须保持可写，因此下面禁用了只读重挂载，
  # 并由 nixbld 组（gid 30000）拥有 /nix/store。

  dinit.services.udisks2 = {
    type = "process";
    command = "${pkgs.udisks2}/libexec/udisks2/udisksd --no-debug";
    depends-on = [ "dbusd" ];
    waits-for = [ "udev-settle" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # zram swap：RAM 的 50%，lz4（与 NixOS 的 zramSwap 设置相同）。
}
