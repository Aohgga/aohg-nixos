# Steam 设备规则；由 udev 规则包提供。
{
  pkgs,
  ...
}:
{
  config = { services.udev.packages = [ pkgs.steam-devices-udev-rules ]; };
}
