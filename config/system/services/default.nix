# 共享的硬件相关服务开关。
{ ... }:
{
  services.accounts-daemon.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.smartd.enable = true;

  programs.fish.enable = true;
  programs.dconf.enable = true;

  aohg.persistence.system.directories = [
    "/var/lib/AccountsService"
    "/var/lib/dbus"
    "/var/lib/udisks2"
  ];
}
