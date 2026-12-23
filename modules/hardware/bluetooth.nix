# 通用蓝牙开关：共享配置只写 aohg.hardware.bluetooth.enable。
{
  config,
  lib,
  ...
}:
{
  options.aohg.hardware.bluetooth.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
  };

  config = lib.mkMerge [
    (lib.mkIf config.aohg.hardware.bluetooth.enable {
      services.bluetooth.enable = true;
    })
    (lib.mkIf config.aohg.hardware.bluetooth.enable {
      aohg.persistence.system.directories = [ "/var/lib/bluetooth" ];
    })
  ];
}
