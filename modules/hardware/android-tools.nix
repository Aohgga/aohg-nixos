# Android 工具与 USB udev 规则。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.android-tools;
in
{
  options.android-tools = {
    enable = lib.mkEnableOption "Android platform tools and udev rules";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.android-tools ];

    aohg.persistence.home.directories = [ ".android" ];

    services.udev.packages = [
      (pkgs.writeTextDir "etc/udev/rules.d/51-android.rules" ''
        # adb: USB interface class ff/42/01
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ENV{ID_USB_INTERFACES}=="*ff4201*", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # fastboot: USB interface class ff/42/03
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ENV{ID_USB_INTERFACES}=="*ff4203*", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # Google/Android vendor: MTP/debug/other modes
        SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # Samsung download/Odin mode
        SUBSYSTEM=="usb", ATTR{idVendor}=="04e8", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # Qualcomm EDL (9008/900e/901d)
        SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", ATTR{idProduct}=="9008", GROUP="wheel", MODE="0660", TAG+="uaccess"
        SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", ATTR{idProduct}=="900e", GROUP="wheel", MODE="0660", TAG+="uaccess"
        SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", ATTR{idProduct}=="901d", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # Common Android vendors: Xiaomi, OnePlus/OPPO, MediaTek
        SUBSYSTEM=="usb", ATTR{idVendor}=="2717", GROUP="wheel", MODE="0660", TAG+="uaccess"
        SUBSYSTEM=="usb", ATTR{idVendor}=="2a70", GROUP="wheel", MODE="0660", TAG+="uaccess"
        SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", GROUP="wheel", MODE="0660", TAG+="uaccess"
        # Serial ADB
        SUBSYSTEM=="tty", KERNEL=="ttyACM*", ATTRS{idVendor}=="18d1", ATTRS{idProduct}=="4ee0", GROUP="wheel", MODE="0660", TAG+="uaccess"
      '')
    ];
  };
}
