# 主机层：蓝牙。
{ ... }:
{
  services.bluetooth.enable = true;
    aohg.persistence.system.directories = [
      "/var/lib/bluetooth"
    ];
}
