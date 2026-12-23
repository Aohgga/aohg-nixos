# 主机层：uinput 设备权限（ydotool 后端需要）。
{ pkgs, ... }:
{
  hardware.uinput.enable = true;

  services.udev.packages = [
    (pkgs.writeTextDir "etc/udev/rules.d/99-uinput.rules" ''
      KERNEL=="uinput", GROUP="input", MODE="0660", TAG+="uaccess"
    '')
  ];
}
